# Lecture 07 answers

## Exercise

Paste the filtered plan from STEP 3 item 5.

- STEP 3 final plan line: `Plan: 36 to add, 0 to change, 0 to destroy.`
- STEP 3 block from `# aws_lambda_function.chat will be created` through the closing brace

```text
  # aws_lambda_function.chat will be created
  + resource "aws_lambda_function" "chat" {
      + architectures                  = (known after apply)
      + arn                            = (known after apply)
      + code_sha256                    = (known after apply)
      + filename                       = "./.build/chat_lambda.zip"
      + function_name                  = "simplechat-chat"
      + handler                        = "index.lambda_handler"
      + id                             = (known after apply)
      + invoke_arn                     = (known after apply)
      + last_modified                  = (known after apply)
      + memory_size                    = 128
      + package_type                   = "Zip"
      + publish                        = false
      + qualified_arn                  = (known after apply)
      + qualified_invoke_arn           = (known after apply)
      + region                         = "us-east-1"
      + reserved_concurrent_executions = -1
      + response_streaming_invoke_arn  = (known after apply)
      + role                           = (known after apply)
      + runtime                        = "python3.14"
      + signing_job_arn                = (known after apply)
      + signing_profile_version_arn    = (known after apply)
      + skip_destroy                   = false
      + source_code_hash               = "wLaoooYIl62rRhr3LpcUN2ME5TSAPDCbkJJ6kz9TmP8="
      + source_code_size               = (known after apply)
      + tags_all                       = {
          + "Environment" = "Dev"
          + "ManagedBy"   = "Terraform"
          + "Project"     = "simplechat"
        }
      + timeout                        = 30
      + version                        = (known after apply)

      + environment {
          + variables = {
              + "MODEL_ID"                = "us.amazon.nova-lite-v1:0"
              + "SHARED_BEDROCK_ROLE_ARN" = "arn:aws:iam::<ACCOUNT_ID>:role/simplechat-shared-bedrock"
            }
        }

      + ephemeral_storage (known after apply)

      + logging_config (known after apply)

      + tracing_config (known after apply)
    }
```

- STEP 4 final apply line: `Apply complete! Resources: 36 added, 0 changed, 0 destroyed.`
- STEP 4 `cloudfront_distribution_id`: `E299GSJY5J1XR`
- STEP 5 unauthenticated API result (first curl line): `HTTP/1.1 401 Unauthorized`
- STEP 5 Lambda logs (filtered using the command in the exercise)

```text
2026-12-07T17:01:32.783Z Using model: us.amazon.nova-lite-v1:0
2026-12-07T17:01:34.176Z Switching to the shared Bedrock role (temporary, for lecture 7): arn:aws:iam::<COURSE_ACCOUNT_ID>:role/simplechat-shared-bedrock
2026-12-07T17:01:35.737Z Bedrock response: {"output": {"message": {"content": [{"text": "Terraform is an open-source infrastructure-as-code (IaC) tool that allows users to define and provision data center infrastructure using a high-level configuration language known as HashiCorp Configuration Language (HCL). It enables efficient, reusable, and secure management of cloud services and on-premises resources through automation."}], "role": "assistant"}}, "stopReason": "end_turn", "usage": {"inputTokens": 7, "outputTokens": 66, "totalTokens": 73, "cacheReadInputTokenCount": 0, "cacheWriteInputTokenCount": 0}}
2026-12-07T17:01:35.745Z REPORT RequestId: 4bf28f7f-… Duration: 5619.57 ms  Billed Duration: 6049 ms  Memory Size: 128 MB  Max Memory Used: 92 MB  Init Duration: 428.53 ms
```

- Observations and questions:
  - I worked on my own Windows 11 laptop (VS Code + Git Bash, Terraform 1.17.2, AWS CLI 2.43.1, Node 26) instead of Codespaces. Three local problems blocked me before the plan: (1) the laptop clock was about 8.5 minutes fast, which made the access-portal "Set new password" page fail with "It's not you, it's us" and the CLI fail with `InvalidSignatureException: Signature not yet current` (AWS allows 5 minutes); syncing Windows time fixed both. (2) Git Bash rewrites arguments starting with `/` (e.g. `/aws/lambda/...`) into Windows paths, so I set `MSYS_NO_PATHCONV=1`. (3) The SSO session expired within about an hour, so `terraform output` failed with "No valid credential sources" until `aws sso login`.
  - `allowed_account_ids` did its job: my first plan stopped with "AWS account ID not allowed" because the value in `terraform.tfvars` did not match the signed-in account. Nothing was created.
  - The 401 came from API Gateway's Cognito authorizer: the log shows no Lambda run for that curl request, so an unauthenticated caller cannot run Lambda or spend Bedrock tokens.
  - My account has no Bedrock daily token allowance yet (`ThrottlingException: Too many tokens per day` from the CLI), so the Lambda switched to the course's shared Bedrock role. That fallback cost time: 1.4 s passed between `Using model` and the switch (the call on my own account failing and being retried once), and the whole request took 5.6 s plus 0.43 s cold start (`Init Duration`).

## Homework

- Progress (Basic / Implementation / Advanced 1 / Advanced 2): **Basic, Implementation, Advanced 1 and Advanced 2-1 done; Advanced 2-2 stopped at the first checkpoint** (the AI's plan did not match expectations, so I rejected it; see 2-2).
- Work performed:
  - **Basic**: verified sign-in, answers and logs; mapped `terraform state list` to the architecture; estimated monthly cost.
  - **Implementation**: changed `model_id` from Nova Lite to `us.amazon.nova-micro-v1:0`, read the plan (one in-place update), compared the same question, then rolled back.
  - **Advanced 1**: added Gemini (`gemini-3.5-flash-lite`) as an alternative endpoint in `simplechat/lambda/index.py`, using `urllib.request` (no new package) and an API key read from AWS Secrets Manager. The provider is chosen from `MODEL_ID` (`gemini-…` → Gemini, otherwise Bedrock), so the frontend contract (`response`, `conversationHistory`) did not change. Then I restored Bedrock.
  - **Advanced 2**: published Lambda versions and pointed API Gateway at a `live` alias; ran a 10% canary of Nova Micro, switched, rolled back, and reconciled drift caused by changing the alias outside Terraform. Then repeated deploy → canary → switch with an AI agent under human approval at three checkpoints.

- Basic results (operation, access, architecture and monthly estimate):
  - **Operation** (signed-in question "What is Terraform in two sentences?", 2026-12-07 17:01 UTC / 21:01 Dubai): model `us.amazon.nova-lite-v1:0` (through the shared Bedrock role), tokens input **7** / output **66** (total 73), `stopReason: end_turn`, Lambda `Duration` **5,619.57 ms** (billed 6,049 ms), `Init Duration` 428.53 ms (cold start), memory 92 of 128 MB. The browser showed a two-sentence answer: Terraform is an open-source infrastructure-as-code tool using HCL, which automates provisioning of cloud and on-premises resources.
  - **Access:**

| Who / what | Allowed? | Why |
|---|---|---|
| Anyone with the URL | Can load the page (static HTML/JS from CloudFront) | The S3 bucket is private; only CloudFront can read it (Origin Access Control). The page itself contains no secret. |
| Anyone calling the API without signing in | No: `401` from API Gateway | The Cognito authorizer rejects requests without a valid ID token before Lambda runs. |
| Signing up | Nobody | `allow_admin_create_user_only = true`: there is no self sign-up. |
| Signing in | Only the addresses in `allowed_emails` | Terraform creates one Cognito user per address (`aws_cognito_user.allowed`) and sends a temporary password. |
| Lambda | Only API Gateway may invoke it | `aws_lambda_permission.api_gateway` limited to `POST /chat` of this API. |
| Bedrock | Only the Lambda role | `aws_iam_role_policy.chat_lambda_bedrock` (`bedrock:InvokeModel*`). |

  - **Architecture → `terraform state list`:**

| Role | Resources |
|---|---|
| CDN | `aws_cloudfront_distribution.website`, `aws_cloudfront_origin_access_control.website` |
| Static files | `aws_s3_bucket.website` (+ `_public_access_block`, `_cors_configuration`, `_policy`), `aws_s3_object.frontend["…"]` (hashed assets), `aws_s3_object.index_html`, `aws_s3_object.config_js` |
| Sign-in | `aws_cognito_user_pool.chatbot`, `aws_cognito_user_pool_client.chatbot`, `aws_cognito_user.allowed["<EMAIL>"]` |
| API entry | `aws_api_gateway_rest_api.chatbot`, `_resource.chat`, `_authorizer.cognito`, `_method.chat_post`, `_integration.chat_post`, `_method.options`, `_integration.options`, `_method_response.options`, `_integration_response.options`, `_gateway_response.cors`, `_deployment.chatbot`, `_stage.prod` |
| Request handling | `aws_lambda_function.chat`, `aws_lambda_permission.api_gateway`, `aws_iam_role.chat_lambda` |
| Answers (Bedrock) | `aws_iam_role_policy.chat_lambda_bedrock` (permission + `MODEL_ID` env var on the function) |
| Logs | `aws_cloudwatch_log_group.chat_lambda` (7-day retention), `aws_iam_role_policy_attachment.chat_lambda_basic` |

  `terraform state list` shows **44** entries: the 36 resources above plus 8 data sources (`data.aws_caller_identity.current`, `data.aws_region.current`, `data.archive_file.chat_lambda`, three `data.aws_iam_policy_document.*`, two `data.aws_cloudfront_*_policy.*`), which are read, not created.
  Not in the list: the state bucket (made by the script, not by this configuration) and Bedrock itself (a managed service, nothing to create).

  - **Monthly estimate** (100 users × 10 questions × 20 days = **20,000 calls**; model from `terraform output model_id` = Nova Lite). Rates from the Bedrock pricing page, US East, on-demand: Nova Lite input **$0.00006 / 1K tokens**, output **$0.00024 / 1K tokens**.
    - Single question (measured: 7 in / 66 out): 20,000 × (7/1000 × 0.00006 + 66/1000 × 0.00024) = 20,000 × $0.0000163 ≈ **$0.33 / month**.
    - Ongoing conversation: history is re-sent every turn. In a 5-turn conversation, turn *n* sends about (n−1) × 73 + 7 tokens, so the average input is about 153 tokens per call: 20,000 × (153/1000 × 0.00006 + 66/1000 × 0.00024) ≈ **$0.50 / month**. Up to `MAX_HISTORY_MESSAGES = 20`, input keeps growing with the conversation, so long chats can cost several times more.
    - Other charges (before free tier): Lambda 20,000 requests × ~6 s billed × 128 MB ≈ 15,000 GB-s (about $0.25, plus $0.004 for requests); API Gateway REST 20,000 requests (about $0.07); CloudFront and S3 for page loads (cents); CloudWatch Logs ingestion, since every call logs the full payload and response (a few MB, cents). The 6 s Lambda time is inflated by the shared-role fallback; with direct Bedrock access it would be about 1.5 s.
    - Total at this volume: **about $1 per month**, of which inference is half. Costs scale with tokens, so history length and `maxTokens` matter more than the number of services.

- Where you used AI and what you verified yourself: I used Claude to prepare the Advanced 1 and Advanced 2 code changes and to explain the plans. I read every plan myself before `apply` (target account, counts, replacements, IAM), ran every command myself, checked the logs and the browser answers, and wrote the results from my own output. In 2-2 an AI agent ran the commands, but only after my approval at each checkpoint.
- Observations and questions:
  - Saving the plan (`-out=day7.tfplan`) and applying that file means what I reviewed is exactly what runs; Terraform refuses a stale plan.
  - The browser answer and the logs matched: after signing in, the chat page showed the same two-sentence answer that the `Bedrock response` log line contains, so the whole path CloudFront → Cognito → API Gateway → Lambda → Bedrock worked.
  - Most of the inference cost comes from output tokens (66 output vs 7 input, and output is 4× the price per token), but in a real conversation the re-sent history makes input grow every turn. Trimming history or summarising it would matter more than switching services.
  - Question: in a team, who should be allowed to run `terraform apply` — individual developers, or only a CI pipeline that applies a plan reviewed in a pull request?

### Implementation

- Change and reason: `model_id = "us.amazon.nova-micro-v1:0"` in `terraform.tfvars` (was `us.amazon.nova-lite-v1:0`). Reason: Nova Micro is text-only and cheaper per token than Lite; a chat helper for short questions may not need Lite, so I wanted to see whether answer quality and latency hold up.
- Plan differences (final line and changed resources): `Plan: 0 to add, 1 to change, 0 to destroy.` Only `aws_lambda_function.chat` is updated in place:

```text
  # aws_lambda_function.chat will be updated in-place
              ~ "MODEL_ID"                = "us.amazon.nova-lite-v1:0" -> "us.amazon.nova-micro-v1:0"
Plan: 0 to add, 1 to change, 0 to destroy.
```

  No bucket, distribution or API resource is replaced; the output `model_id` changes too. Apply: `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.` (7 s).
- Before/after results for the same question ("What is Terraform in two sentences?", sent with `aws lambda invoke` and the same payload for both, so the input is identical):

| | Nova Lite (before / after rollback) | Nova Micro (after change) |
|---|---|---|
| Answer | "Terraform is an open-source infrastructure as code (IaC) tool that allows users to define and provision data center infrastructure using … HCL. It enables efficient, reusable, and versioned infrastructure management across various cloud providers and on-premises environments." | "Terraform is an open-source Infrastructure as Code (IaC) tool developed by HashiCorp that allows users to define and provision infrastructure using … HCL or JSON. It enables automated, safe, and efficient management of cloud and on-premises resources across multiple platforms through a declarative approach." |
| Tokens in / out | 7 / 65 (browser run earlier: 7 / 66) | 7 / 74 |
| `stopReason` | `end_turn` | `end_turn` |
| Lambda Duration | 5,906.94 ms (Init 298.06 ms) | 5,176.51 ms (Init 343.53 ms) |
| Inference for 20,000 calls (Lite $0.00006 / $0.00024, Micro $0.000035 / $0.00014 per 1K in/out) | ≈ $0.32 | ≈ $0.21 (about 35% less) |

  Both answers are correct and exactly two sentences; Micro's is slightly more specific (it names HashiCorp, JSON and "declarative"). On this simple question I saw no quality loss. The durations are not a fair speed comparison: each apply replaced the Lambda's environment, so both calls were cold starts, and both went through the shared-Bedrock fallback (the failed call on my own account plus a retry happens first). One sample per model is also too few; latency would need repeated warm calls.
- Rollback procedure and result: set `model_id = "us.amazon.nova-lite-v1:0"` again in `terraform.tfvars` (ignored by Git, so restored by hand; `git status` showed no tracked file under `simplechat/` changed), `terraform plan -out=day7.tfplan` → `Plan: 0 to add, 1 to change, 0 to destroy.` (`MODEL_ID` micro → lite), applied (`0 added, 1 changed, 0 destroyed`, 8 s). The next call logged `Using model: us.amazon.nova-lite-v1:0`, and a final `terraform plan` reported `No changes. Your infrastructure matches the configuration.`

### Advanced 1

The code is in `lectures/07/homework_code/advanced1/` (the deployed files were restored afterwards, as the course requires).

- Provider and model: Google Gemini API, `gemini-3.5-flash-lite` (`model_id = "gemini-3.5-flash-lite"` in `terraform.tfvars`).
- API details (authentication and request/response format):

| | Bedrock (before) | Gemini (after) |
|---|---|---|
| Auth | Lambda's IAM role (SigV4, no key) | `x-goog-api-key` header with an API key |
| Call | `bedrock-runtime` `invoke_model` (boto3) | `POST https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent` with Python's `urllib.request` (no extra package to bundle) |
| Request | `messages[{role, content[{text}]}]`, `inferenceConfig.maxTokens` | `contents[{role, parts[{text}]}]`, `assistant` → `model`, `generationConfig.maxOutputTokens` |
| Answer | `output.message.content[0].text` | `candidates[0].content.parts[].text` |
| Tokens | `usage.inputTokens / outputTokens` | `usageMetadata.promptTokenCount / candidatesTokenCount` |

  `index.py` picks the provider from `MODEL_ID` (`gemini-…` → Gemini, anything else → the unchanged Bedrock path). The conversion is applied only to the outgoing request and the returned text, so the frontend contract (`message`, `response`, `conversationHistory` with `user`/`assistant`) did not change. I set a 20 s timeout (below API Gateway's 29 s limit) and one retry on 429/500/503.
- First, a minimal request from my laptop: "Tell me the story of Momotaro in three lines." → three-line answer, `promptTokenCount` 13, `candidatesTokenCount` 103.
- How the API key was provided (omit the key): stored with the AWS CLI as the secret `simplechat/gemini-api-key` (`create-secret`, then `put-secret-value` to make sure it held the current key), so it is not in Terraform variables or state. `lambda.tf` reads only the secret's metadata with `data "aws_secretsmanager_secret"`, adds a separate `aws_iam_role_policy.chat_lambda_gemini_secret` allowing `secretsmanager:GetSecretValue` on that one ARN, and passes the ARN as `GEMINI_SECRET_ARN`. `index.py` reads the value once per warm container and caches it; it never logs the key. Plan:

```text
  # aws_iam_role_policy.chat_lambda_gemini_secret[0] will be created
                      + Action   = "secretsmanager:GetSecretValue"
  # aws_lambda_function.chat will be updated in-place
              + "GEMINI_SECRET_ARN"       = "arn:aws:secretsmanager:us-east-1:<ACCOUNT_ID>:secret:simplechat/gemini-api-key-r8o96a"
              ~ "MODEL_ID"                = "us.amazon.nova-lite-v1:0" -> "gemini-3.5-flash-lite"
Plan: 1 to add, 1 to change, 0 to destroy.
```

  Apply: `Apply complete! Resources: 1 added, 1 changed, 0 destroyed.`
- Observed failures and evidence for cause and fix:
  1. `create-secret` → `ResourceExistsException: … the secret simplechat/gemini-api-key already exists`. Cause: I had created it in an earlier attempt. Fix: `put-secret-value` to overwrite the value instead of creating it again.
  2. `git status` showed `api_gateway.tf`, `lambda.tf`, `outputs.tf`, `variables.tf` and `lambda_alias.tf` modified: I had copied the Advanced 2 files on top of the Advanced 1 files, so the Gemini `lambda.tf` had been overwritten. Evidence that nothing had been deployed: after `git restore` and removing `lambda_alias.tf`, `terraform plan` reported `No changes`. Fix: copied only the two Advanced 1 files. Lesson: check `git status` before every plan.
- Results (Lambda logs, same question as Basic):

```text
2026-12-10T09:19:34.938Z Using model: gemini-3.5-flash-lite
2026-12-10T09:19:35.414Z Loaded the Gemini API key from Secrets Manager
2026-12-10T09:19:37.325Z Gemini HTTP 200 in 1.91s (attempt 1)
2026-12-10T09:19:37.325Z Gemini response: {"modelVersion": "gemini-3.5-flash-lite", "finishReason": "STOP", "usageMetadata": {"promptTokenCount": 8, "candidatesTokenCount": 58, "totalTokenCount": 66, ...}, "text": "Terraform is an open-source infrastructure as code (IaC) tool that allows you to define and provision data center infrastructure using a declarative configuration language. It enables teams to safely and predictably create, change, and improve cloud resources across multiple providers like AWS, Azur"}
2026-12-10T09:19:37.339Z REPORT RequestId: a5caf77a-… Duration: 4173.20 ms  Billed Duration: 4525 ms  Memory Size: 128 MB  Max Memory Used: 92 MB  Init Duration: 351.44 ms
```

  (My code logs only the first 300 characters of the text; the full answer reached the caller.) Compared with Nova Lite: a correct two-sentence answer, 8 / 58 tokens vs 7 / 65, and the whole Lambda run took 4.2 s vs about 5.9 s, because there was no shared-Bedrock fallback; Gemini itself answered in 1.9 s, and reading the secret took 0.5 s on the cold start.
- Restoration before Advanced 2: `git restore ../lambda/index.py lambda.tf` (`git status` clean), `model_id = "us.amazon.nova-lite-v1:0"` by hand. The plan removed `aws_iam_role_policy.chat_lambda_gemini_secret[0]` and reverted the Lambda code and `MODEL_ID`, and I applied it. Afterwards the log showed `Using model: us.amazon.nova-lite-v1:0` and `terraform plan` reported `No changes. Your infrastructure matches the configuration.` The secret is kept until final cleanup.

### Advanced 2

The code is in `lectures/07/homework_code/advanced2/`: `publish = true`, `lambda_alias.tf` (`live` alias with `routing_config`), the `stable_version`/`canary_weight` variables, the `chat_lambda_latest_version` output, and API Gateway pointing at the alias (`uri = aws_lambda_alias.live.invoke_arn`, permission `qualifier = "live"`).

- 2-1 criteria set before Green:
  1. Zero errors on Green.
  2. Green warm duration (calls without `Init Duration`) at most 2× Blue's median.
  3. Answers complete (`stopReason: end_turn`) and relevant.
  4. Fewer than 3 Green samples → invoke 30 more times before deciding.
- 2-1 Green change: `model_id = "us.amazon.nova-micro-v1:0"` (Blue = version 1, Nova Lite; Green = version 2, Nova Micro), `stable_version = "1"`, `canary_weight = 0.1`.
- 2-1 final plan lines for alias, canary, switch and rollback:
  - Alias: `Plan: 3 to add, 3 to change, 2 to destroy.` — `aws_lambda_alias.live` created; `publish false -> true`; integration `uri` to the alias; `aws_lambda_permission.api_gateway must be replaced` (`qualifier = "live"` forces replacement); `aws_api_gateway_deployment.chatbot must be replaced`; stage updated. Nothing else destroyed. Afterwards `chat_lambda_latest_version = "1"`.
  - Canary: `Plan: 0 to add, 2 to change, 0 to destroy.` — `MODEL_ID` lite → micro (publishes version 2) and the alias gets `additional_version_weights`. After apply: `get-alias` → primary `1`, `{"2": 0.1}`.
  - Switch (`stable_version = "2"`, `canary_weight = 0`): `Plan: 0 to add, 1 to change, 0 to destroy.` — alias only, `function_version = "1" -> "2"`, `routing_config` removed. 10 of 10 invocations ran on version 2.
  - Rollback (`stable_version = "1"`): `Plan: 0 to add, 1 to change, 0 to destroy.` — `function_version = "2" -> "1"`.
- 2-1 canary counts by version and observed differences: two loops of 30 calls to `simplechat-chat:live`:

```text
     28 1        (first 30)
      2 2
     27 1        (second 30, because Green had fewer than 3 samples)
      3 2
```

  5 of 60 calls (8%) went to Green, close to the 10% weight. From the logs (the stream name shows the version, e.g. `2026/12/10/[2]…`):

| Version | Calls in logs | Model (`Using model:`) | Errors | `stopReason` | Warm duration, median (range) |
|---|---|---|---|---|---|
| 1 (Blue) | 58 | us.amazon.nova-lite-v1:0 | 0 | 57 `end_turn`, 1 `max_tokens` | 516 ms (380–3,062) |
| 2 (Green) | 5 | us.amazon.nova-micro-v1:0 | 0 | 5 `end_turn` | 384 ms (329–440) |

  Green sample answer to "Hello": "Hello! How can I assist you today? Whether you have questions, need information, or just want to chat, I'm here to help. What's on your mind?" (1 input / 38 output tokens). The one `max_tokens` was on Blue: an earlier, longer test answer about hobbies that hit the 512-token limit, not a canary call. `Switching to the shared` appeared 0 times: by 10 December my own account's Bedrock quota was active, which is why calls took about 0.5 s instead of the 5–6 s on 7 December.
- 2-1 switch or rollback decision and reason: **switch**. Green met all four criteria: 5 samples, 0 errors, median 384 ms vs Blue's 516 ms (well under 2×), and all answers complete. Note that 5 samples of a one-word prompt is a small test; a real release would need more calls and realistic questions.
- 2-1 rollback time: **23 s** from starting `terraform apply` to the first call that ran on version 1 (`start=$(date +%s); terraform apply day7.tfplan; until [ "$(chk)" = "1" ]; do sleep 1; done`). The alias change itself took about 1 s; most of the time is Terraform refreshing state. The log then showed `[1] … Using model: us.amazon.nova-lite-v1:0` although `terraform.tfvars` still says Nova Micro: version 1 is immutable, so rolling back needs no rebuild.
- 2-1 drift after changing the alias outside Terraform and how you reconciled it: `aws lambda update-alias --function-name simplechat-chat --name live --function-version 2` (as in an emergency fix from the console), then `terraform plan` showed `~ function_version = "2" -> "1"`: Terraform detected the manual change and planned to undo it. I decided **the code is authoritative**, because the next routine `apply` by anyone would silently revert an unrecorded change anyway; an emergency change must be written back into `terraform.tfvars` afterwards. I applied the plan, and `terraform plan` then reported `No changes. Your infrastructure matches the configuration.`
- 2-2 AI used and prompt: **Gemini CLI** in the repository root, automatic approval off. The Pro model was unavailable ("Usage limit reached for all Pro models"; the API reported `limit: 0` for `gemini-3.1-pro` on the free tier, retry in about 21 h), so it fell back to `gemini-3-flash-preview`. Before starting I made version 2 (Nova Micro, the 2-1 winner) the stable Blue (`stable_version = "2"`, plan `0 to add, 1 to change, 0 to destroy`, `function_version "1" -> "2"`), so that Green would differ by one change only. Prompt:

```text
Help me deploy the simplechat Lambda with Blue/Green routing through the live alias. Work in simplechat/terraform and follow section 2-1 of lectures/07/problem.md. I use Git Bash on Windows; AWS_PROFILE is already set. Blue is the current stable_version "2".

Green change: in simplechat/lambda/index.py set inferenceConfig maxTokens to 16 so answers are truncated. Then in terraform.tfvars keep stable_version = "2" and set canary_weight = 0.1.
Acceptance criteria: zero errors, Green warm latency at most twice Blue, no truncation (stopReason is not max_tokens), at least 3 Green samples.

Stop and report before applying Green, after measuring the canary, and before applying a switch or rollback. Wait for my explicit approval each time. Report the plan (final Plan: line and changed resources), then a table of version counts, errors, latencies and stopReason with a justified recommendation. To measure, invoke simplechat-chat:live 30 times with a realistic question such as "What is Terraform in two sentences?" and count ExecutedVersion, then read the CloudWatch logs (the log stream name contains the version, e.g. [3]). Always save plans with terraform plan -out=day7.tfplan and apply only the plan file I approved. Keep -auto-approve off. Avoid terraform destroy, state commands, force-unlock and AWS settings changes. Edit only terraform.tfvars and simplechat/lambda/index.py. Leave account IDs, emails and tokens out of reports. Stop and ask if anything differs from expectations.
```

- 2-2 deployment report and decision: the agent read `problem.md`, `index.py`, `lambda_alias.tf` and the Terraform folder, listed the published versions (latest `2`), then made exactly the two requested edits: `"maxTokens": 512` → `16` in `index.py`, and `canary_weight = 0` → `0.1` in `terraform.tfvars` (I approved this edit with "Allow once"). Its plan, however, was **`Plan: 0 to add, 1 to change, 0 to destroy`, with only `aws_lambda_alias.live` `function_version = "1" -> "2"`**. I expected `0 to add, 2 to change, 0 to destroy`: the Lambda updated with the new code (publishing version 3) and the alias gaining a 0.1 weight for it. The Lambda change was missing, and the alias was shown as being on version 1 although I had just moved it to 2. **Decision: rejected. Nothing was applied.** I told it to stop, not to apply, and to show the exact command, directory and full plan. Instead of reporting, it kept inspecting files and asked again to print `terraform.tfvars`, which I refused. I did not find the cause of the mismatch before cleaning up; possible causes are that it ran Terraform from a different shell (PowerShell, see below) or an inconsistent working directory, so its plan did not reflect the edited files.
- 2-2 canary report and decision: not reached. Because the first checkpoint failed, no Green version was deployed and no canary was measured.
- 2-2 switch report and decision: not reached. The alias stayed on the version I set myself; I then cleaned up the whole stack (see Cleanup).
- 2-2 AI mistakes or rule violations and differences from 2-1:
  - **It ran commands without asking**: `cat terraform.tfvars`, `aws lambda list-versions-by-function` and `ls` ran as read-only commands with no approval prompt. `terraform.tfvars` contains my account ID and email, so they were sent to the AI provider, against the prompt's instruction to keep them out. "Approval for every action" was not true for reads; I should have kept that file out of its reach.
  - **Wrong shell**: on Windows, Gemini CLI runs commands in PowerShell, not Git Bash, although I said I use Git Bash. Its first command failed (`The token '&&' is not a valid statement separator in this version`), and it rewrote it with `;`. Shell differences like this are a real risk when an agent writes commands for you.
  - **It did not stop when the plan differed from expectations**, although the prompt said to; it moved on to more investigation. The human checkpoint was what caught the problem.
  - It kept to the other rules: no `-auto-approve`, no `apply`, no `destroy` or state commands, and it edited only the two allowed files.
  - Compared with 2-1: in 2-1 I typed each command and read every line of output; the agent was quicker to make the edits, but it hid most output behind "lines hidden (Ctrl+O to show)", so I had to check more carefully, not less. The quota limit also showed that an agent-based workflow can stop for reasons unrelated to the task. My conclusion: an AI agent is useful for preparing edits and plans, but the plan review and the apply decision must stay with a person, and secrets (`terraform.tfvars`, `backend.hcl`) should be kept out of the agent's reach.

## Cleanup

- Cleanup status: done on 2026-12-10, after the homework runs. Before destroying, I restored `index.py` (the agent's `maxTokens` edit) and set `canary_weight = 0`.
- Final `terraform destroy` line: `Destroy complete! Resources: 37 destroyed.` (the 36 base resources plus the `live` alias)
- Final state bucket deletion line (redact the account ID): `./simplechat/scripts/delete-state-bucket.sh` removed `simplechat-tfstate-<ACCOUNT_ID>-us-east-1` after I typed the bucket name to confirm. The Gemini secret was deleted with `aws secretsmanager delete-secret --secret-id simplechat/gemini-api-key --force-delete-without-recovery`. I then restored the course's Terraform files with `git restore` (my versions are kept in `lectures/07/homework_code/`).