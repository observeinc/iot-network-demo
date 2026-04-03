data "observe_workspace" "main" {
  name = var.workspace_name
}

data "observe_dataset" "otel_logs" {
  workspace = data.observe_workspace.main.oid
  name      = "Kubernetes Explorer/OpenTelemetry Logs"
}

# ---------------------------------------------------------------------------
# Base dataset: Facility Logs
# ---------------------------------------------------------------------------

resource "observe_dataset" "facility_logs" {
  workspace = data.observe_workspace.main.oid
  name      = "Trulieve/Facility Logs"

  inputs = {
    "otel_logs" = data.observe_dataset.otel_logs.oid
  }

  stage {
    pipeline = <<-EOT
      make_col body:object(parse_json(body, options(allow_duplicate_keys: true)))
      filter string(resource_attributes['k8s.container.name']) = "log-generator"

      make_col severity:string(body.severity),
        facility_id:string(body['facility.id']),
        device_id:string(body['device.id']),
        pos_id:string(body['pos.id']),
        transaction_id:string(body['transaction.id']),
        gateway_device_id:string(body['pos.gateway_device_id'])

      pick_col
        timestamp,
        severity,
        body,
        facility_id,
        device_id,
        pos_id,
        transaction_id,
        gateway_device_id,
        attributes,
        resource_attributes

      interface "log"
    EOT
  }
}

# ---------------------------------------------------------------------------
# Resource: Facility
# ---------------------------------------------------------------------------

resource "observe_dataset" "facility" {
  workspace = data.observe_workspace.main.oid
  name      = "Trulieve/Facility"

  inputs = {
    "facility_logs" = observe_dataset.facility_logs.oid
  }

  stage {
    pipeline = <<-EOT
      make_col
        facility_name:string(body['facility.name']),
        facility_type:string(body['facility.type']),
        facility_region:string(body['facility.region']),
        facility_latitude:float64(body['facility.latitude']),
        facility_longitude:float64(body['facility.longitude'])

      make_resource
        facility_name,
        facility_type,
        facility_region,
        facility_latitude,
        facility_longitude,
        primary_key(facility_id)

      set_label facility_name
    EOT
  }
}

# ---------------------------------------------------------------------------
# Resource: Network Device
# ---------------------------------------------------------------------------

resource "observe_dataset" "network_device" {
  workspace = data.observe_workspace.main.oid
  name      = "Trulieve/Network Device"

  inputs = {
    "facility_logs" = observe_dataset.facility_logs.oid
  }

  stage {
    pipeline = <<-EOT
      filter not is_null(device_id)

      make_col
        device_type:string(body['device.type']),
        device_model:string(body['device.model']),
        device_firmware:string(body['device.firmware']),
        device_role:string(body['device.role']),
        device_status:string(body['device.status']),
        device_cpu_pct:float64(body['device.cpu_pct']),
        device_memory_pct:float64(body['device.memory_pct']),
        wan1_status:string(body['network.wan1_status']),
        wan1_latency_ms:int64(body['network.wan1_latency_ms']),
        wan1_loss_pct:float64(body['network.wan1_loss_pct'])

      make_resource
        device_type,
        device_model,
        device_firmware,
        device_role,
        device_status,
        device_cpu_pct,
        device_memory_pct,
        wan1_status,
        wan1_latency_ms,
        wan1_loss_pct,
        facility_id,
        primary_key(device_id)

      set_label device_id
    EOT
  }
}

# ---------------------------------------------------------------------------
# Resource: POS Terminal
# ---------------------------------------------------------------------------

resource "observe_dataset" "pos_terminal" {
  workspace = data.observe_workspace.main.oid
  name      = "Trulieve/POS Terminal"

  inputs = {
    "facility_logs" = observe_dataset.facility_logs.oid
  }

  stage {
    pipeline = <<-EOT
      filter not is_null(pos_id)

      make_col
        pos_model:string(body['pos.model']),
        pos_gateway_device_id:string(body['pos.gateway_device_id'])

      make_resource
        pos_model,
        pos_gateway_device_id,
        facility_id,
        primary_key(pos_id)

      set_label pos_id
    EOT
  }
}

# ---------------------------------------------------------------------------
# Log: Transactions (sessionized)
# ---------------------------------------------------------------------------

resource "observe_dataset" "transactions" {
  workspace = data.observe_workspace.main.oid
  name      = "Trulieve/Transactions"

  inputs = {
    "facility_logs" = observe_dataset.facility_logs.oid
  }

  stage {
    pipeline = <<-EOT
      filter string(body['event.type']) = "pos.transaction"
        or string(body['event.type']) = "pos.transaction_failed"
        or string(body['event.type']) = "pos.payment_authorized"

      make_col
        event_type:string(body['event.type']),
        transaction_type:string(body['transaction.type']),
        transaction_status:string(body['transaction.status']),
        transaction_items_count:int64(body['transaction.items_count']),
        transaction_amount_cents:coalesce(int64(body['payment.amount_cents']), int64(body['transaction.subtotal_cents'])),
        transaction_error_code:string(body['transaction.error_code']),
        transaction_processing_ms:int64(body['transaction.processing_ms']),
        payment_method:string(body['transaction.payment_method']),
        payment_status:string(body['payment.status'])

      pick_col
        timestamp,
        facility_id,
        pos_id,
        gateway_device_id,
        event_type,
        transaction_id,
        transaction_type,
        transaction_status,
        transaction_items_count,
        transaction_amount_cents,
        transaction_error_code,
        transaction_processing_ms,
        payment_method,
        payment_status

      make_session options(expiry:5m),
        event_type:last_not_null(event_type),
        transaction_type:last_not_null(transaction_type),
        transaction_status:last_not_null(transaction_status),
        transaction_items_count:last_not_null(transaction_items_count),
        transaction_amount_cents:last_not_null(transaction_amount_cents),
        transaction_error_code:last_not_null(transaction_error_code),
        transaction_processing_ms:last_not_null(transaction_processing_ms),
        payment_method:last_not_null(payment_method),
        payment_status:last_not_null(payment_status),
        facility_id:last_not_null(facility_id),
        pos_id:last_not_null(pos_id),
        gateway_device_id:last_not_null(gateway_device_id),
        group_by(transaction_id)

      interface "log"
    EOT
  }
}

# ---------------------------------------------------------------------------
# Metric: Transaction Metrics
# ---------------------------------------------------------------------------

resource "observe_dataset" "transaction_metrics" {
  workspace = data.observe_workspace.main.oid
  name      = "Trulieve/Transaction Metrics"

  inputs = {
    "transactions" = observe_dataset.transactions.oid
  }

  stage {
    pipeline = <<-EOT
      make_event

      timechart 1m,
        transaction_amount_dollars:sum(transaction_amount_cents)/100,
        failure_count:sum(if(transaction_status="timeout", 1, 0)),
        transaction_count:count(),
        processing_latency:tdigest_agg(transaction_processing_ms),
        group_by(transaction_status, payment_method, facility_id, pos_id, gateway_device_id)

      make_metric
        transaction_amount_dollars,
        failure_count,
        transaction_count,
        processing_latency,
        tags(transaction_status, payment_method, facility_id, pos_id, gateway_device_id)

      set_metric
        options(
          type:"delta",
          unit:"$",
          description:"Total transaction amount in dollars.",
          rollup:"sum",
          aggregate:"sum"
        ),
        "transaction_amount_dollars"

      set_metric
        options(
          type:"delta",
          description:"Count of failed transactions.",
          rollup:"sum",
          aggregate:"sum"
        ),
        "failure_count"

      set_metric
        options(
          type:"delta",
          description:"Total transaction count.",
          rollup:"sum",
          aggregate:"sum"
        ),
        "transaction_count"
    EOT
  }
}

# ---------------------------------------------------------------------------
# Links
# ---------------------------------------------------------------------------

resource "observe_link" "facility_logs_to_transactions" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.facility_logs.oid
  target    = observe_dataset.transactions.oid
  fields    = ["transaction_id"]
  label     = "Transactions"
}

resource "observe_link" "facility_logs_to_network_device" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.facility_logs.oid
  target    = observe_dataset.network_device.oid
  fields    = ["device_id"]
  label     = "Network Device"
}

resource "observe_link" "facility_logs_to_pos_terminal" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.facility_logs.oid
  target    = observe_dataset.pos_terminal.oid
  fields    = ["pos_id"]
  label     = "POS Terminal"
}

resource "observe_link" "facility_logs_to_facility" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.facility_logs.oid
  target    = observe_dataset.facility.oid
  fields    = ["facility_id"]
  label     = "Facility"
}

# THE CAUSAL LINK: POS Terminal -> Network Device (via gateway_device_id)
resource "observe_link" "pos_terminal_to_gateway" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.pos_terminal.oid
  target    = observe_dataset.network_device.oid
  fields    = ["pos_gateway_device_id:device_id"]
  label     = "Gateway Device"
}

# Transaction -> Network Device (via gateway_device_id on the transaction)
resource "observe_link" "transactions_to_gateway" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.transactions.oid
  target    = observe_dataset.network_device.oid
  fields    = ["gateway_device_id:device_id"]
  label     = "Gateway Device"
}

# Transaction -> Facility
resource "observe_link" "transactions_to_facility" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.transactions.oid
  target    = observe_dataset.facility.oid
  fields    = ["facility_id"]
  label     = "Facility"
}

# Transaction -> POS Terminal
resource "observe_link" "transactions_to_pos_terminal" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.transactions.oid
  target    = observe_dataset.pos_terminal.oid
  fields    = ["pos_id"]
  label     = "POS Terminal"
}

# Network Device -> Facility
resource "observe_link" "network_device_to_facility" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.network_device.oid
  target    = observe_dataset.facility.oid
  fields    = ["facility_id"]
  label     = "Facility"
}

# POS Terminal -> Facility
resource "observe_link" "pos_terminal_to_facility" {
  workspace = data.observe_workspace.main.oid
  source    = observe_dataset.pos_terminal.oid
  target    = observe_dataset.facility.oid
  fields    = ["facility_id"]
  label     = "Facility"
}
