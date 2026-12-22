output "budget_name" {
  description = "Name of the monthly cost budget."
  value       = aws_budgets_budget.monthly.name
}

output "budget_arn" {
  description = "ARN of the monthly cost budget."
  value       = aws_budgets_budget.monthly.arn
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic receiving budget notifications."
  value       = aws_sns_topic.budget_alerts.arn
}

output "deny_policy_arn" {
  description = "ARN of the deny-all IAM policy attached by the budget action, or null if enable_actions is false."
  value       = try(aws_iam_policy.deny_all[0].arn, null)
}
