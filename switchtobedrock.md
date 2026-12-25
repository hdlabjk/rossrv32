# Switching from GitHub Copilot models to Claude Opus on AWS Bedrock (2026-12-25)

## Q1. Access control

> By using AWS Bedrock, we target access control to the LLM. Access to the license is limited by local machine, user and time. User John can access the LLM only from the EC2 VM assigned to him during business hours. He cannot access it from his laptop or after hours.

### A1.

You can enforce all three conditions with AWS IAM. One consequence comes first, though: **the Bedrock calls must originate from John's EC2 VM**. That rules out GitHub's organization-level BYOK, where GitHub's servers call Bedrock, because those calls can't be tied to John's machine.

#### Overall design

```
John's laptop ──(RDP/DCV or SSH only)──▶ John's EC2 VM (VS Code + Vivado run here)
                                              │ instance role: llm-john
                                              ▼
                                  Bedrock VPC endpoint (PrivateLink)
                                              ▼
                                  Bedrock (Claude Opus inference profile)
```

| Requirement | How it's enforced |
|---|---|
| **User** | Only an IAM role dedicated to John (`llm-john`) can call Bedrock. That role is attached only to his EC2 VM. His normal SSO login (permission set) has no Bedrock permissions at all. Only John can log in to the VM: restrict SSM Session Manager or RDP access with an `Owner=john` tag condition. |
| **Machine** | The role can only call Bedrock through the Bedrock VPC endpoint (`aws:SourceVpce`). The role's credentials are also locked to the EC2 instance they were issued to (`aws:EC2InstanceSourceVPC` and `aws:EC2InstanceSourcePrivateIPv4`), so copied credentials don't work on his laptop. Enforce IMDSv2 with a hop limit of 1. |
| **Time** | IAM has no repeating "every weekday 9–18" condition. `aws:CurrentTime` only accepts fixed timestamps. So a scheduled job rewrites the time window each business day (details below). |

#### IAM policy for role `llm-john` (example)

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowClaudeViaVpcEndpoint",
      "Effect": "Allow",
      "Action": ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"],
      "Resource": [
        "arn:aws:bedrock:*:111122223333:inference-profile/*anthropic.claude-opus*",
        "arn:aws:bedrock:*::foundation-model/anthropic.claude-opus*"
      ],
      "Condition": { "StringEquals": { "aws:SourceVpce": "vpce-0abc123" } }
    },
    {
      "Sid": "DenyCredentialUseOutsideIssuingInstance",
      "Effect": "Deny",
      "Action": "*",
      "Resource": "*",
      "Condition": {
        "StringNotEquals": {
          "aws:EC2InstanceSourceVPC": "${aws:SourceVpc}",
          "aws:EC2InstanceSourcePrivateIPv4": "${aws:VpcSourceIp}"
        },
        "Null": { "aws:EC2InstanceSourceVPC": "false" }
      }
    }
  ]
}
```

The Converse and ConverseStream APIs are authorized by the same two actions, so this covers them as well. Restricting by the `aws:EC2InstanceSource*` keys is the pattern AWS documents for this case; replace the account ID, endpoint ID and model ARNs with your own.

#### Enforcing business hours

A Lambda function, triggered every business day by EventBridge Scheduler, rewrites an inline policy with that day's time window. It **fails closed**: if the job doesn't run, access stops.

- At 08:55 JST on business days (cron with time zone `Asia/Tokyo`; a holiday calendar can skip holidays), the Lambda writes an inline policy that allows access only inside today's window. It uses two Deny statements, with times in UTC:
  ```json
  {
    "Version": "2012-10-17",
    "Statement": [
      { "Sid": "DenyBeforeStart", "Effect": "Deny", "Action": "bedrock:*", "Resource": "*",
        "Condition": { "DateLessThan":    { "aws:CurrentTime": "2026-12-25T00:00:00Z" } } },
      { "Sid": "DenyAfterEnd",    "Effect": "Deny", "Action": "bedrock:*", "Resource": "*",
        "Condition": { "DateGreaterThan": { "aws:CurrentTime": "2026-12-25T09:00:00Z" } } }
    ]
  }
  ```
  (00:00Z = 09:00 JST, 09:00Z = 18:00 JST.)
- Because the window uses fixed dates, access **expires at 18:00 automatically** even if nothing else runs. If the Lambda fails on a business day, John has no access that day. It never fails open.
- To stop work at 18:00 immediately, this deny is evaluated on every request, so calls already in progress after 18:00 are refused. Optionally, also stop the EC2 instance on a schedule.

#### Points that matter for your tools

1. **VS Code must run on the EC2 VM.** Use a Windows EC2 with RDP or Amazon DCV, or run VS Code in the VM. Vivado is there anyway. If VS Code runs on the laptop and only connects to the VM remotely (for example with Remote-SSH), the model call could come from the laptop and be denied. Depending on the harness and the BYOK setting, VS Code can make that call from the laptop side.
2. **The model call path:** VS Code on the VM, using Claude Code with Bedrock or a LiteLLM gateway inside the VPC, both using the instance role. Organization-level BYOK through GitHub is **not usable** here, because GitHub's servers make the call.
3. **Close the other routes to an LLM:**
   - If John also has a GitHub Copilot seat, he can still use GitHub-hosted models from his laptop. Either don't assign a seat, or use organization policy to disable the GitHub-hosted models.
   - Block direct Anthropic and OpenAI APIs from company devices with your proxy or firewall.
4. **John must not be able to change any of this:** his own permissions must not allow `iam:*`, `ec2:AssociateIamInstanceProfile` or `ec2:ModifyInstanceMetadataOptions`. Enforce it with an SCP or permission boundary so it holds regardless of his roles.
5. **Audit:** use CloudTrail for the Bedrock API calls, enable Bedrock model invocation logging, and use a per-user application inference profile to track each user's cost.
6. **The AMD documentation search (RAG)** is separate from this control. Queries go from the VM to `ross.amd.com` unless you host the RAG inside the VPC and set `vivadoAI.docSearchUrl`.

---

## Q2. VS Code setup

> OK, to switch from GitHub Copilot to Bedrock, what do I need to do in VS Code?

### A2.

These steps assume VS Code runs on John's EC2 VM and calls Bedrock with the VM's instance role. The cleanest approach is to run a small gateway (LiteLLM) **on the VM itself** and register it in VS Code as a custom model. That way no AWS keys are stored in VS Code, and every call goes out from the VM through the VPC endpoint, so all the IAM controls still apply.

#### 0. Check the VM first
```powershell
aws sts get-caller-identity          # should show the llm-john role
aws bedrock-runtime converse --model-id <inference-profile-id> --messages '[{"role":"user","content":[{"text":"hi"}]}]' --region <region>
```
The Bedrock VPC endpoint must have **private DNS enabled**. Otherwise `bedrock-runtime` resolves to the public endpoint and the `aws:SourceVpce` condition denies the call.

#### 1. Run LiteLLM on the VM (localhost only)
`litellm.yaml`:
```yaml
model_list:
  - model_name: claude-opus-bedrock
    litellm_params:
      model: bedrock/converse/<inference-profile-id>   # e.g. jp./apac./us. anthropic.claude-opus-...
      aws_region_name: <region>
      # no keys: uses the instance role via the AWS SDK default chain
general_settings:
  master_key: <random local key>
```
```powershell
pip install "litellm[proxy]"
litellm --config litellm.yaml --host 127.0.0.1 --port 4000
```
Register it as a Windows service or a logon task so it starts automatically. The `bedrock/converse/` prefix makes LiteLLM use the Converse API.

#### 2. Add the model in VS Code
1. Command Palette → **Chat: Manage Language Models** → **Add Models** → **Custom Endpoint**.
2. URL: `http://127.0.0.1:4000`. API type: **Anthropic Messages** (or Chat Completions). Key: the LiteLLM `master_key`.
3. In the `chatLanguageModels.json` that VS Code opens, set the model to `claude-opus-bedrock` and enable tool calling. The fields below come from VS Code's documented example; keep the provider section exactly as VS Code generated it:
   ```json
   "models": [{
     "id": "claude-opus-bedrock",
     "name": "Claude Opus (Bedrock)",
     "url": "http://127.0.0.1:4000",
     "toolCalling": true,
     "vision": true,
     "maxInputTokens": 200000,
     "maxOutputTokens": 32000
   }]
   ```
   `toolCalling: true` is required. Without it, the model doesn't appear for agent use, and the Vivado MCP and AMD RAG tools won't work.

#### 3. VS Code settings (user `settings.json`)
```json
"chat.agentHost.byokModels.enabled": true
```
Then select **Claude Opus (Bedrock)** in the chat model picker.

#### 4. Check the AMD tools
- Open the tools picker (🛠) and confirm that `vivado-mcp-server` and `amd-doc-search` are enabled. They're independent of the model, so nothing changes there.
- Quick test: ask "Search the Vivado docs for MIG No Buffer system clock". It should call `vivado_doc_search`, and the call should appear in the LiteLLM log and CloudTrail.

#### 5. Remove access to GitHub-hosted models
- If John keeps a Copilot seat, the GitHub-hosted models are still in the picker, and still usable from his laptop. Either don't assign a seat, or disable those models with organization Copilot policy.
- Test this first: depending on the VS Code version, the Copilot harness may still require a GitHub sign-in even when you only use your own key.
- Inline code completions, semantic search and embeddings always use GitHub, not your own key. Turn them off if they're not allowed.

#### Things to watch
- **Run VS Code on the VM:** open it over RDP or Amazon DCV. If VS Code runs on the laptop and only connects to the VM remotely, the model call can come from the laptop and be blocked, which is what the policy is designed to do.
- **After 18:00:** LiteLLM returns Bedrock's AccessDenied error and the chat shows an error. That's expected.
- **Reports like `report2.md`:** AIU and premium-request figures no longer apply. Use the LiteLLM logs, CloudWatch and the per-user application inference profile costs instead.

If you prefer not to run a gateway, there are two alternatives:
- A Bedrock model-provider extension that uses the AWS default credential chain. Search `@tag:language-models` in the Extensions view.
- Claude Code with `CLAUDE_CODE_USE_BEDROCK=1`. In that case you'd register the AMD MCP servers (`vivado-mcp-server` and `amd-doc-search`) manually.
