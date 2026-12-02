data "aws_ssm_parameter" "slack_webhook_url" {
  name = data.terraform_remote_state.infra.outputs.slack_webhook_parameter
}

resource "grafana_contact_point" "alerts" {
  name = "slack-and-mail"

  slack {
    url   = data.aws_ssm_parameter.slack_webhook_url.value
    title = "[{{ .Status | toUpper }}] {{ .CommonLabels.alertname }}"
    text  = "{{ range .Alerts }}{{ .Annotations.summary }}\n{{ end }}"
  }

  sns {
    topic   = data.terraform_remote_state.infra.outputs.alerts_topic_arn
    subject = "[{{ .Status | toUpper }}] {{ .CommonLabels.alertname }}"

    settings = {
      topic_arn = data.terraform_remote_state.infra.outputs.alerts_topic_arn
      message   = "{{ range .Alerts }}{{ .Annotations.summary }}\n{{ end }}"
    }
  }
}

resource "grafana_notification_policy" "this" {
  contact_point   = grafana_contact_point.alerts.name
  group_by        = ["alertname", "role"]
  group_wait      = "30s"
  group_interval  = "5m"
  repeat_interval = "4h"
}
