// AI DISCLOSURE: Written with help from Claude (Anthropic, 2026). Reviewed by Georges Ndongmo Ngepi.
// Run in: Azure portal -> Cosmos DB account -> Data Explorer -> orderdb -> "Open Mongo Shell" (or mongosh).
// Paste the lines below. The result must equal ADX query 06_proof_totals.kql.
use orderdb

db.orders.aggregate([
  { $unwind: "$items" },
  { $group: {
      _id: null,
      orderIds: { $addToSet: "$orderid" },
      lineItems: { $sum: 1 },
      units: { $sum: "$items.quantity" },
      revenue: { $sum: { $multiply: ["$items.quantity", "$items.price"] } }
  } },
  { $project: { _id: 0, orders: { $size: "$orderIds" }, lineItems: 1, units: 1, revenue: { $round: ["$revenue", 2] } } }
])

// Orders by status (0 = Pending, 1 = Processing, 2 = Complete) - compare with 05_fulfilment_backlog.kql
db.orders.aggregate([ { $group: { _id: "$status", orders: { $sum: 1 } } }, { $sort: { _id: 1 } } ])

// Spot check one order (replace the id)
db.orders.find({ orderid: "PASTE-ORDER-ID-HERE" })
