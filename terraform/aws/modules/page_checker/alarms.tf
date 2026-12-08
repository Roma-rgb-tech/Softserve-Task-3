resource "aws_cloudwatch_metric_alarm" "site_down" {
  for_each                  = var.sites
  alarm_name                = "${var.name}-${each.key}-down"
  alarm_description         = "Availability of ${each.value}: ALARM after 3 failed checks in a row, INSUFFICIENT_DATA when checks stop reporting, OK when it returns HTTP 200 again"
  namespace                 = "PageChecker"
  metric_name               = "SiteAvailable"
  dimensions                = { Url = each.value }
  statistic                 = "Minimum"
  period                    = 300
  evaluation_periods        = 3
  datapoints_to_alarm       = 3
  threshold                 = 1
  comparison_operator       = "LessThanThreshold"
  treat_missing_data        = "missing"
  alarm_actions             = [aws_sns_topic.alerts.arn]
  ok_actions                = [aws_sns_topic.alerts.arn]
  insufficient_data_actions = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "site_still_down" {
  for_each            = var.sites
  alarm_name          = "${var.name}-${each.key}-still-down"
  alarm_description   = "Availability of ${each.value}: reminder after 30 minutes of failed checks"
  namespace           = "PageChecker"
  metric_name         = "SiteAvailable"
  dimensions          = { Url = each.value }
  statistic           = "Minimum"
  period              = 300
  evaluation_periods  = 6
  datapoints_to_alarm = 6
  threshold           = 1
  comparison_operator = "LessThanThreshold"
  treat_missing_data  = "missing"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "run_failed" {
  alarm_name          = "${var.name}-run-failed"
  alarm_description   = "Page checker Lambda runs that ended with an error"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  dimensions          = { FunctionName = aws_lambda_function.this.function_name }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}
