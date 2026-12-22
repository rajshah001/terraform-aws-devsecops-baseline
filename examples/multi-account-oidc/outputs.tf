output "github_actions_role_arn" {
  description = "ARN of the deploy-account role GitHub Actions assumes through OIDC."
  value       = module.github_actions_oidc.role_arn
}

output "hop_role_arn" {
  description = "ARN of the deploy-account hop role that may assume the target-account role."
  value       = aws_iam_role.hop.arn
}

output "target_role_arn" {
  description = "ARN of the role created in the target account."
  value       = aws_iam_role.target.arn
}

output "workflow_snippet" {
  description = "GitHub Actions job snippet that walks the hop chain: GitHub OIDC, deploy-account hop role, then the target-account role with the external ID."
  value       = <<-EOT
    permissions:
      id-token: write
      contents: read
    steps:
      - name: Assume the deploy-account GitHub Actions role
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${module.github_actions_oidc.role_arn}
          aws-region: ${var.aws_region}
      - name: Hop into the target account
        env:
          HOP_ROLE_ARN: ${aws_iam_role.hop.arn}
          TARGET_ROLE_ARN: ${aws_iam_role.target.arn}
          EXTERNAL_ID: ${var.external_id}
        run: |
          assume() {
            local creds
            creds=$(aws sts assume-role "$@" \
              --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)
            read -r key secret token <<< "$creds"
            export AWS_ACCESS_KEY_ID="$key" AWS_SECRET_ACCESS_KEY="$secret" AWS_SESSION_TOKEN="$token"
          }
          assume --role-arn "$HOP_ROLE_ARN" --role-session-name github-hop
          assume --role-arn "$TARGET_ROLE_ARN" --external-id "$EXTERNAL_ID" --role-session-name github-deploy
  EOT
}
