# Ocean events: second speed-layer path, same pattern as air (ADR 001).
locals {
  ocean_pubsub_agent = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
  ocean_webhook_sa   = "serviceAccount:${var.project_id}@appspot.gserviceaccount.com"
}

resource "google_pubsub_topic" "ocean_events" {
  name                       = "ocean-events"
  message_retention_duration = "604800s"
  labels                     = { course = "cloud-computing-srh", session = "06" }
  depends_on                 = [google_project_service.services]
}

resource "google_bigquery_table" "ocean_events_raw" {
  dataset_id          = var.dataset_id
  table_id            = "ocean_events_raw"
  deletion_protection = false

  time_partitioning {
    type  = "DAY"
    field = "publish_time"
  }

  schema = jsonencode([
    { name = "subscription_name", type = "STRING" },
    { name = "message_id", type = "STRING" },
    { name = "publish_time", type = "TIMESTAMP" },
    { name = "attributes", type = "JSON" },
    { name = "data", type = "JSON" },
  ])
}

resource "google_bigquery_table_iam_member" "ocean_pubsub_writes" {
  dataset_id = var.dataset_id
  table_id   = google_bigquery_table.ocean_events_raw.table_id
  role       = "roles/bigquery.dataEditor"
  member     = local.ocean_pubsub_agent
}

resource "google_pubsub_subscription" "ocean_to_bigquery" {
  name  = "ocean-events-to-bigquery"
  topic = google_pubsub_topic.ocean_events.id

  bigquery_config {
    table          = "${google_bigquery_table.ocean_events_raw.project}.${var.dataset_id}.${google_bigquery_table.ocean_events_raw.table_id}"
    write_metadata = true
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dead_letter.id
    max_delivery_attempts = 5
  }

  expiration_policy { ttl = "" }
  depends_on = [google_bigquery_table_iam_member.ocean_pubsub_writes]
}

resource "google_pubsub_subscription_iam_member" "ocean_dlq_sub" {
  subscription = google_pubsub_subscription.ocean_to_bigquery.name
  role         = "roles/pubsub.subscriber"
  member       = local.ocean_pubsub_agent
}

resource "google_pubsub_topic_iam_member" "ocean_webhook_publishes" {
  topic  = google_pubsub_topic.ocean_events.name
  role   = "roles/pubsub.publisher"
  member = local.ocean_webhook_sa
}
