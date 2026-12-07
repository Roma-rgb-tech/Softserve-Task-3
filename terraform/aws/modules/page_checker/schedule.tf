resource "aws_cloudwatch_event_rule" "check" {
  for_each            = var.sites
  name                = "${var.name}-${each.key}"
  schedule_expression = var.check_rate
}

resource "aws_cloudwatch_event_target" "check" {
  for_each = var.sites
  rule     = aws_cloudwatch_event_rule.check[each.key].name
  arn      = aws_lambda_function.this.arn
  input    = jsonencode({ url = each.value })
}

resource "aws_lambda_permission" "check" {
  for_each      = var.sites
  statement_id  = "AllowEventBridge-${each.key}"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.this.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.check[each.key].arn
}
