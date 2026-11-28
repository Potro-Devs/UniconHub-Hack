-- Delivery receipts contain only responses the authenticated actor already owns.
CREATE TABLE IF NOT EXISTS mobile_delivery_receipts (
  actor_key TEXT NOT NULL,
  route TEXT NOT NULL,
  mutation_key TEXT NOT NULL,
  request_hash TEXT NOT NULL,
  response_status INTEGER NOT NULL CHECK(response_status BETWEEN 200 AND 299),
  response_json TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (actor_key, route, mutation_key)
);
