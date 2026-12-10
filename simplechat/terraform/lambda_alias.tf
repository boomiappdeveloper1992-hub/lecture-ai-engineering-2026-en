# Lecture 07 Advanced 2: Blue/Green and canary through a Lambda alias.
# API Gateway calls the "live" alias, so switching versions needs no frontend change.
resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = aws_lambda_function.chat.function_name
  function_version = coalesce(var.stable_version, aws_lambda_function.chat.version)

  # Route traffic to the newest version only when canary_weight is greater than zero.
  dynamic "routing_config" {
    for_each = var.canary_weight > 0 ? [1] : []
    content {
      additional_version_weights = {
        (aws_lambda_function.chat.version) = var.canary_weight
      }
    }
  }

  lifecycle {
    precondition {
      condition     = var.canary_weight == 0 || (var.stable_version != null && var.stable_version != aws_lambda_function.chat.version)
      error_message = "When canary_weight is greater than zero, set stable_version to an earlier version."
    }
  }
}
