#!/bin/bash
# add_subscribers.sh - Adiciona subscribers ao MongoDB

echo "=================================================="
echo "  ADICIONANDO SUBSCRIBERS AO MONGODB"
echo "=================================================="

# UE 1 - Slice 1 (Internet)
echo "📱 A adicionar UE1 (IMSI: 999700000000001)..."
mongosh open5gs --eval '
db.subscribers.updateOne(
  { "imsi": "999700000000001" },
  {
    $set: {
      "imsi": "999700000000001",
      "security": {
        "k": "8baf473f2f8fd09487cccbd7097c6862",
        "opc": "8e27b6af4873264a5d0de446e1305bd4",
        "amf": "8000",
        "sqn": NumberLong("0")
      },
      "ambr": {
        "downlink": { "value": 1, "unit": 3 },
        "uplink": { "value": 1, "unit": 3 }
      },
      "slice": [
        {
          "sst": 1,
          "default_indicator": true,
          "session": [
            {
              "name": "internet",
              "type": 3,
              "ambr": {
                "downlink": { "value": 1, "unit": 3 },
                "uplink": { "value": 1, "unit": 3 }
              },
              "qos": {
                "index": 9,
                "arp": {
                  "priority_level": 8,
                  "pre_emption_capability": 1,
                  "pre_emption_vulnerability": 1
                }
              }
            }
          ]
        }
      ],
      "access_restriction_data": 32,
      "subscriber_status": 0,
      "network_access_mode": 0,
      "subscribed_rau_tau_timer": 12
    }
  },
  { upsert: true }
)
'

# UE 2 - Slice 2 (Slice2)
echo "📱 A adicionar UE2 (IMSI: 999700000000002)..."
mongosh open5gs --eval '
db.subscribers.updateOne(
  { "imsi": "999700000000002" },
  {
    $set: {
      "imsi": "999700000000002",
      "security": {
        "k": "8baf473f2f8fd09487cccbd7097c6862",
        "opc": "8e27b6af4873264a5d0de446e1305bd4",
        "amf": "8000",
        "sqn": NumberLong("0")
      },
      "ambr": {
        "downlink": { "value": 1, "unit": 3 },
        "uplink": { "value": 1, "unit": 3 }
      },
      "slice": [
        {
          "sst": 2,
          "sd": "112233",
          "default_indicator": true,
          "session": [
            {
              "name": "slice2",
              "type": 3,
              "ambr": {
                "downlink": { "value": 1, "unit": 3 },
                "uplink": { "value": 1, "unit": 3 }
              },
              "qos": {
                "index": 5,
                "arp": {
                  "priority_level": 1,
                  "pre_emption_capability": 1,
                  "pre_emption_vulnerability": 1
                }
              }
            }
          ]
        }
      ],
      "access_restriction_data": 32,
      "subscriber_status": 0,
      "network_access_mode": 0,
      "subscribed_rau_tau_timer": 12
    }
  },
  { upsert: true }
)
'

echo ""
echo "✅ Subscribers adicionados!"
echo ""
echo "🔍 A verificar subscribers na base de dados..."
mongosh open5gs --eval "db.subscribers.find({}, {imsi: 1, slice: 1}).pretty()"

echo ""
echo "=================================================="
