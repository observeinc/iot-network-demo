locals {
  name__observe_dashboard_facility_fleet_overview = "Trulieve Facility Fleet Overview (TF)"

  binding__dashboard_facility_fleet_overview__dataset_transactions       = observe_dataset.transactions.id
  binding__dashboard_facility_fleet_overview__dataset_transaction_metrics = observe_dataset.transaction_metrics.id
  binding__dashboard_facility_fleet_overview__dataset_facility           = observe_dataset.facility.id
  binding__dashboard_facility_fleet_overview__dataset_facility_logs      = observe_dataset.facility_logs.id
  binding__dashboard_facility_fleet_overview__workspace_default          = data.observe_workspace.main.oid

  name__observe_dashboard_facility_drill_down = "Trulieve Facility Drill-down (TF)"

  binding__dashboard_facility_drill_down__dataset_transactions       = observe_dataset.transactions.id
  binding__dashboard_facility_drill_down__dataset_transaction_metrics = observe_dataset.transaction_metrics.id
  binding__dashboard_facility_drill_down__dataset_facility           = observe_dataset.facility.id
  binding__dashboard_facility_drill_down__dataset_facility_logs      = observe_dataset.facility_logs.id
  binding__dashboard_facility_drill_down__dataset_network_device     = observe_dataset.network_device.id
  binding__dashboard_facility_drill_down__dataset_pos_terminal       = observe_dataset.pos_terminal.id
  binding__dashboard_facility_drill_down__workspace_default          = data.observe_workspace.main.oid
}

# ===========================================================================
# Dashboard 1: Facility Fleet Overview
# ===========================================================================

resource "observe_dashboard" "facility_fleet_overview" {
  entity_tags = {}
  layout = jsonencode(
    {
      autoPack = true
      gridLayout = {
        sections = [
          {
            card = {
              cardType = "section"
              closed   = false
              title    = "Dashboard content"
            }
            items = [
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-facility-health"
                }
                layout = {
                  h = 19
                  w = 7
                  x = 0
                  y = 0
                }
              },
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-facility-map"
                }
                layout = {
                  h = 19
                  w = 5
                  x = 7
                  y = 0
                }
              },
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-failed-txn-amount"
                }
                layout = {
                  h = 16
                  w = 6
                  x = 0
                  y = 19
                }
              },
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-wan-loss"
                }
                layout = {
                  h = 16
                  w = 6
                  x = 6
                  y = 19
                }
              },
            ]
          },
        ]
      }
      stageListLayout = {
        isModified      = false
        selectedStageId = "stage-facility-health"
        timeRange = {
          display               = "Past 60 minutes"
          endTime               = null
          millisFromCurrentTime = 3600000
          originalDisplay       = "Past 60 minutes"
          startTime             = null
          timeRangeInfo = {
            key        = "PRESETS"
            name       = "Presets"
            presetType = "PAST_60_MINUTES"
          }
        }
      }
    }
  )
  name = local.name__observe_dashboard_facility_fleet_overview
  stages = jsonencode(
    [
      {
        id = "stage-facility-health"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_transactions}"
            datasetPath = null
            inputName   = "Trulieve/Transactions"
            inputRole   = "Data"
            stageId     = null
          },
          {
            datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_facility}"
            datasetPath = null
            inputName   = "Facility"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth = false
            cellValuePresentation = [
              [
                "txn_failure_rate",
                {
                  numberFormat = {
                    options = {
                      maximumFractionDigits = 2
                      minimumFractionDigits = 2
                    }
                    thresholds = {
                      defaultColor  = "Blue"
                      drawType      = "Lines"
                      mode          = "Value"
                      startingColor = "Green"
                      target        = "fill"
                      thresholds = [
                        {
                          exceedsColor = "Yellow"
                          value        = 5
                        },
                        {
                          exceedsColor = "Red"
                          value        = 15
                        },
                      ]
                    }
                  }
                  stringFormat = {
                    color = {
                      valueColors = []
                    }
                  }
                },
              ],
            ]
            columnOrderOverride = []
            columnVisibility = [
              ["facility_longitude", false],
              ["facility_latitude", false],
              ["facility_region", true],
            ]
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 574
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 0
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_transactions}"
              id          = "query-input-txn-001"
              inputName   = "Trulieve/Transactions"
              inputRole   = "Data"
              isUserInput = true
            },
            {
              datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_facility}"
              id          = "query-input-fac-001"
              inputName   = "Facility"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "Facility Health"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Transactions"
              id            = "step-input-001"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-opal-001"
              index         = 1
              isPinned      = false
              opal = [
                "statsby txn_failure_rate:sum(if(transaction_status=\"timeout\", 1, 0))/count()*100, group_by(facility_id)",
                "lookup ^Facility,",
                "    \"facility_name\": ^Facility.facility_name,",
                "    \"facility_type\": ^Facility.facility_type,",
                "    \"facility_region\": ^Facility.facility_region,",
                "    \"facility_latitude\": ^Facility.facility_latitude,",
                "    \"facility_longitude\": ^Facility.facility_longitude",
              ]
              type = "unknown"
            },
            {
              action = {
                params = {
                  columns = [
                    {
                      asc = false
                      id  = "txn_failure_rate"
                    },
                  ]
                }
                summary = null
                type    = "SortDescending"
              }
              customSummary = ""
              id            = "step-sort-001"
              index         = 2
              isPinned      = false
              opal = [
                "sort desc(txn_failure_rate)",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "table"
          }
        }
        params = null
        pipeline = <<-EOT
                    statsby txn_failure_rate:sum(if(transaction_status="timeout", 1, 0))/count()*100, group_by(facility_id)
                    lookup ^Facility,
                        "facility_name": ^Facility.facility_name,
                        "facility_type": ^Facility.facility_type,
                        "facility_region": ^Facility.facility_region,
                        "facility_latitude": ^Facility.facility_latitude,
                        "facility_longitude": ^Facility.facility_longitude

                    sort desc(txn_failure_rate)
                EOT
      },
      {
        id = "stage-facility-map"
        input = [
          {
            datasetId   = null
            datasetPath = null
            inputName   = "Facility Health_-fhlth"
            inputRole   = "Data"
            stageId     = "stage-facility-health"
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth       = false
            cellValuePresentation       = []
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 1210
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 1
          inputList = [
            {
              id          = "query-input-map-001"
              inputName   = "Facility Health_-fhlth"
              inputRole   = "Data"
              isUserInput = false
              stageId     = "stage-facility-health"
            },
          ]
          isInternal = false
          label      = "Facility Map"
          managers = [
            {
              id         = "vis-map-001"
              isDisabled = false
              type       = "Vis"
              vis = {
                config = {
                  colorConfigType  = "Mapping"
                  colorMapPointsBy = ["txn_failure_rate"]
                  colorMapping = [
                    {
                      color = "Red"
                      key   = ""
                    },
                  ]
                  legend = {
                    type    = "list"
                    visible = false
                  }
                  type = "geographic_map"
                }
                source = {
                  table = {
                    latitudeField  = "facility_latitude"
                    longitudeField = "facility_longitude"
                    transformType  = "none"
                    type           = "geographic_map"
                  }
                  topK = {
                    k    = 100
                    order = "Top"
                    type  = "Auto"
                  }
                  type = "table"
                }
                type = "singleValue"
              }
            },
          ]
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps        = []
          type         = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "vis"
          }
        }
        params   = null
        pipeline = ""
      },
      {
        id = "stage-failed-txn-amount"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_transaction_metrics}"
            datasetPath = null
            inputName   = "Trulieve/Transaction Metrics"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth       = false
            cellValuePresentation       = []
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 0
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 2
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_transaction_metrics}"
              id          = "query-input-txnm-001"
              inputName   = "Trulieve/Transaction Metrics"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "Failed Transaction Amount by Facility"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Transaction Metrics"
              id            = "step-input-txnm-001"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-opal-txnm-001"
              index         = 1
              isPinned      = false
              opal = [
                "filter transaction_status = \"timeout\"",
                "align 2m, transaction_amount_dollars:sum(m(\"transaction_amount_dollars\"))",
                "aggregate sum(transaction_amount_dollars), group_by(facility_id)",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "vis"
          }
        }
        params = null
        pipeline = <<-EOT
                    filter transaction_status = "timeout"
                    align 2m, transaction_amount_dollars:sum(m("transaction_amount_dollars"))
                    aggregate sum(transaction_amount_dollars), group_by(facility_id)
                EOT
      },
      {
        id = "stage-wan-loss"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_facility_logs}"
            datasetPath = null
            inputName   = "Trulieve/Facility Logs"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth       = false
            cellValuePresentation       = []
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 0
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 3
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_fleet_overview__dataset_facility_logs}"
              id          = "query-input-logs-001"
              inputName   = "Trulieve/Facility Logs"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "WAN Loss % by Facility"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Facility Logs"
              id            = "step-input-logs-001"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-opal-logs-001"
              index         = 1
              isPinned      = false
              opal = [
                "filter string(body['event.type']) = \"device.health\" and string(body['device.type']) = \"MX\"",
                "make_col wan1_loss_pct:float64(body['network.wan1_loss_pct'])",
                "timechart 2m, max(wan1_loss_pct), group_by(facility_id)",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "vis"
          }
        }
        params = null
        pipeline = <<-EOT
                    filter string(body['event.type']) = "device.health" and string(body['device.type']) = "MX"
                    make_col wan1_loss_pct:float64(body['network.wan1_loss_pct'])
                    timechart 2m, max(wan1_loss_pct), group_by(facility_id)
                EOT
      },
    ]
  )
  workspace = data.observe_workspace.main.oid
}

# ===========================================================================
# Dashboard 2: Facility Drill-down (parameterized by Facility)
# ===========================================================================

resource "observe_dashboard" "facility_drill_down" {
  entity_tags = {}
  layout = jsonencode(
    {
      autoPack = true
      gridLayout = {
        sections = [
          {
            card = {
              cardType = "section"
              closed   = false
              title    = "Dashboard content"
            }
            items = [
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-pos-failures"
                }
                layout = {
                  h = 16
                  w = 6
                  x = 0
                  y = 0
                }
              },
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-gateway-failures"
                }
                layout = {
                  h = 16
                  w = 6
                  x = 6
                  y = 0
                }
              },
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-pos-latency"
                }
                layout = {
                  h = 16
                  w = 6
                  x = 0
                  y = 16
                }
              },
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-device-list"
                }
                layout = {
                  h = 16
                  w = 6
                  x = 6
                  y = 16
                }
              },
              {
                card = {
                  cardType = "stage"
                  stageId  = "stage-wan-loss-device"
                }
                layout = {
                  h = 16
                  w = 12
                  x = 0
                  y = 32
                }
              },
            ]
          },
        ]
      }
      stageListLayout = {
        isModified      = false
        selectedStageId = "stage-pos-failures"
        timeRange = {
          display               = "Past 60 minutes"
          endTime               = null
          millisFromCurrentTime = 3600000
          originalDisplay       = "Past 60 minutes"
          startTime             = null
          timeRangeInfo = {
            key        = "PRESETS"
            name       = "Presets"
            presetType = "PAST_60_MINUTES"
          }
        }
      }
    }
  )
  name = local.name__observe_dashboard_facility_drill_down
  parameters = jsonencode(
    [
      {
        defaultValue = {
          datasetref = {
            datasetId = "$${local.binding__dashboard_facility_drill_down__dataset_facility}"
          }
        }
        id         = "param-facility"
        name       = "Facility"
        valueKind = {
          type = "DATASETREF"
          arrayItemType = {
            type = "DATASETREF"
          }
          keyForDatasetId = "$${local.binding__dashboard_facility_drill_down__dataset_facility}"
        }
      },
    ]
  )
  stages = jsonencode(
    [
      {
        id = "stage-pos-failures"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_transactions}"
            datasetPath = null
            inputName   = "Trulieve/Transactions"
            inputRole   = "Data"
            stageId     = null
          },
          {
            datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_pos_terminal}"
            datasetPath = null
            inputName   = "POS Terminal"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth = false
            cellValuePresentation = [
              [
                "txn_failure_rate",
                {
                  numberFormat = {
                    options = {
                      maximumFractionDigits = 2
                      minimumFractionDigits = 2
                    }
                    thresholds = {
                      defaultColor  = "Blue"
                      drawType      = "Lines"
                      mode          = "Value"
                      startingColor = "Green"
                      target        = "fill"
                      thresholds = [
                        {
                          exceedsColor = "Yellow"
                          value        = 5
                        },
                        {
                          exceedsColor = "Red"
                          value        = 15
                        },
                      ]
                    }
                  }
                  stringFormat = {
                    color = {
                      valueColors = []
                    }
                  }
                },
              ],
            ]
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 574
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 0
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_transactions}"
              id          = "query-input-dd-txn-001"
              inputName   = "Trulieve/Transactions"
              inputRole   = "Data"
              isUserInput = true
            },
            {
              datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_pos_terminal}"
              id          = "query-input-dd-pos-001"
              inputName   = "POS Terminal"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "Transaction Failure Rate by POS Terminal"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Transactions"
              id            = "step-dd-input-001"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-dd-opal-001"
              index         = 1
              isPinned      = false
              opal = [
                "exists facility_id = @Facility.facility_id",
                "statsby txn_failure_rate:sum(if(transaction_status=\"timeout\",1,0))/count()*100, group_by(pos_id)",
                "lookup ^\"POS Terminal\",",
                "    \"pos_gateway_device_id\": ^\"POS Terminal\".pos_gateway_device_id",
                "sort desc(txn_failure_rate)",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "table"
          }
        }
        params = null
        pipeline = <<-EOT
                    exists facility_id = @Facility.facility_id
                    statsby txn_failure_rate:sum(if(transaction_status="timeout",1,0))/count()*100, group_by(pos_id)
                    lookup ^"POS Terminal",
                        "pos_gateway_device_id": ^"POS Terminal".pos_gateway_device_id
                    sort desc(txn_failure_rate)
                EOT
      },
      {
        id = "stage-gateway-failures"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_transactions}"
            datasetPath = null
            inputName   = "Trulieve/Transactions"
            inputRole   = "Data"
            stageId     = null
          },
          {
            datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_network_device}"
            datasetPath = null
            inputName   = "Network Device"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth = false
            cellValuePresentation = [
              [
                "txn_failure_rate",
                {
                  numberFormat = {
                    options = {
                      maximumFractionDigits = 2
                      minimumFractionDigits = 2
                    }
                    thresholds = {
                      defaultColor  = "Blue"
                      drawType      = "Lines"
                      mode          = "Value"
                      startingColor = "Green"
                      target        = "fill"
                      thresholds = [
                        {
                          exceedsColor = "Yellow"
                          value        = 5
                        },
                        {
                          exceedsColor = "Red"
                          value        = 15
                        },
                      ]
                    }
                  }
                  stringFormat = {
                    color = {
                      valueColors = []
                    }
                  }
                },
              ],
            ]
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 574
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 1
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_transactions}"
              id          = "query-input-dd-txn-002"
              inputName   = "Trulieve/Transactions"
              inputRole   = "Data"
              isUserInput = true
            },
            {
              datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_network_device}"
              id          = "query-input-dd-dev-001"
              inputName   = "Network Device"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "Transaction Failure Rate by Gateway Device"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Transactions"
              id            = "step-dd-input-002"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-dd-opal-002"
              index         = 1
              isPinned      = false
              opal = [
                "exists facility_id = @Facility.facility_id",
                "statsby txn_failure_rate:sum(if(transaction_status=\"timeout\",1,0))/count()*100, group_by(gateway_device_id)",
                "lookup ^\"Network Device\",",
                "    \"device_firmware\": ^\"Network Device\".device_firmware",
                "sort desc(txn_failure_rate)",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "table"
          }
        }
        params = null
        pipeline = <<-EOT
                    exists facility_id = @Facility.facility_id
                    statsby txn_failure_rate:sum(if(transaction_status="timeout",1,0))/count()*100, group_by(gateway_device_id)
                    lookup ^"Network Device",
                        "device_firmware": ^"Network Device".device_firmware
                    sort desc(txn_failure_rate)
                EOT
      },
      {
        id = "stage-pos-latency"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_transaction_metrics}"
            datasetPath = null
            inputName   = "Trulieve/Transaction Metrics"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth       = false
            cellValuePresentation       = []
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 0
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 2
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_transaction_metrics}"
              id          = "query-input-dd-met-001"
              inputName   = "Trulieve/Transaction Metrics"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "Processing Latency by POS Terminal"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Transaction Metrics"
              id            = "step-dd-input-003"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-dd-opal-003"
              index         = 1
              isPinned      = false
              opal = [
                "exists facility_id = @Facility.facility_id",
                "align 2m, processing_latency:tdigest_merge(m(\"processing_latency\"))",
                "aggregate tdigest_percentile(processing_latency, 0.95), group_by(pos_id)",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "vis"
          }
        }
        params = null
        pipeline = <<-EOT
                    exists facility_id = @Facility.facility_id
                    align 2m, processing_latency:tdigest_merge(m("processing_latency"))
                    aggregate tdigest_percentile(processing_latency, 0.95), group_by(pos_id)
                EOT
      },
      {
        id = "stage-device-list"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_network_device}"
            datasetPath = null
            inputName   = "Trulieve/Network Device"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth       = false
            cellValuePresentation       = []
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 574
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 3
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_network_device}"
              id          = "query-input-dd-dev-002"
              inputName   = "Trulieve/Network Device"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "Network Device List"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Network Device"
              id            = "step-dd-input-004"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-dd-opal-004"
              index         = 1
              isPinned      = false
              opal = [
                "exists facility_id = @Facility.facility_id",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "table"
          }
        }
        params = null
        pipeline = <<-EOT
                    exists facility_id = @Facility.facility_id
                EOT
      },
      {
        id = "stage-wan-loss-device"
        input = [
          {
            datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_facility_logs}"
            datasetPath = null
            inputName   = "Trulieve/Facility Logs"
            inputRole   = "Data"
            stageId     = null
          },
        ]
        layout = {
          cardLinks          = []
          dataLinks          = []
          dataTableViewState = {
            autoExpandColumnWidth       = false
            cellValuePresentation       = []
            columnOrderOverride         = []
            columnVisibility            = []
            columnWidths                = []
            defaultColumnWidth          = 70
            disableFixedLeftColumns     = false
            minColumnWidth              = 60
            preserveCellAndRowSelection = true
            rowHeights                  = []
            selection = {
              cells                = {}
              columnSelectSequence = []
              columns              = {}
              highlightState       = {}
              rows                 = {}
              selectionType        = "table"
            }
            tableWidth = 0
            viewType   = "Auto"
          }
          disableOutput         = false
          hasCustomTimeOverride = false
          index                 = 4
          inputList = [
            {
              datasetId   = "$${local.binding__dashboard_facility_drill_down__dataset_facility_logs}"
              id          = "query-input-dd-logs-001"
              inputName   = "Trulieve/Facility Logs"
              inputRole   = "Data"
              isUserInput = true
            },
          ]
          isInternal = false
          label      = "WAN Loss % Over Time by Device"
          managers   = []
          queryPresentation = {
            initialRollupFilter = {
              mode = "Last"
            }
            rollup = {}
          }
          serializable = true
          steps = [
            {
              customName    = "Input"
              customSummary = "Trulieve/Facility Logs"
              id            = "step-dd-input-005"
              index         = 0
              isPinned      = false
              opal          = []
              type          = "InputStep"
            },
            {
              customSummary = ""
              id            = "step-dd-opal-005"
              index         = 1
              isPinned      = false
              opal = [
                "exists facility_id = @Facility.facility_id",
                "filter string(body['event.type']) = \"device.health\" and string(body['device.type']) = \"MX\"",
                "make_col wan1_loss_pct:float64(body['network.wan1_loss_pct'])",
                "timechart 2m, max(wan1_loss_pct), group_by(device_id)",
              ]
              type = "unknown"
            },
          ]
          type = "table"
          viewModel = {
            builderOpalTab       = "OPAL"
            inspectRailCollapsed = true
            inspectRailPinned    = false
            inspectRailWidth     = 640
            railCollapseState = {
              inputsOutputs = false
              minimap       = false
              note          = true
              script        = true
            }
            showTimeRuler = true
            stageTab      = "vis"
          }
        }
        params = null
        pipeline = <<-EOT
                    exists facility_id = @Facility.facility_id
                    filter string(body['event.type']) = "device.health" and string(body['device.type']) = "MX"
                    make_col wan1_loss_pct:float64(body['network.wan1_loss_pct'])
                    timechart 2m, max(wan1_loss_pct), group_by(device_id)
                EOT
      },
    ]
  )
  workspace = data.observe_workspace.main.oid
}
