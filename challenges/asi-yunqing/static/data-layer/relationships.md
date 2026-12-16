# Data, API & Shared Parameter Relationships — 云擎开源模型社区平台 (`yunqing`)

- **Extracted Server Business APIs**: **277** (`health_or_metrics`: 24, `client_or_step_call`: 0, total records: 301; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 62 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 4 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 35 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `client_id` | 24 | `u-yq-billing, u-yq-chat, u-yq-comm, u-yq-datasets, u-yq-docs, u-yq-flow, u-yq-idp, u-yq-infer, u-yq-jobs, u-yq-models, u-yq-notebook, u-yq-notify, u-yq-oa, u-yq-ops, u-yq-portal, u-yq-rank, u-yq-search, u-yq-share, u-yq-skills, u-yq-spaces, u-yq-sso, u-yq-storage, u-yq-webhook, u-yq-wiki` | `kb/components/u-yq-billing.yaml:L191` |
| `model_id` | 5 | `u-yq-flow, u-yq-infer, u-yq-jobs, u-yq-notebook, u-yq-rank` | `kb/components/u-yq-flow.yaml:L389` |
| `order_id` | 3 | `u-yq-billing, u-yq-datasets, u-yq-models` | `kb/components/u-yq-billing.yaml:L398` |
| `repo_id` | 5 | `u-yq-billing, u-yq-datasets, u-yq-models, u-yq-portal, u-yq-search` | `kb/components/u-yq-billing.yaml:L669` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-yq-billing` | `wallets` | 5 | `username, balance_cents, compute_units, plan, updated_at` |
| `u-yq-billing` | `orders` | 9 | `id, username, sku, title, amount_cents, status, invoice_no, created_at` |
| `u-yq-billing` | `ledger` | 8 | `id, username, kind, amount_cents, compute_delta, ref_id, note, created_at` |
| `u-yq-billing` | `entitlement_tasks` | 12 | `id, order_id, task_type, username, sku, target_service, target_id, status` |
| `u-yq-billing` | `consume_receipts` | 5 | `idempotency_key, username, units, reason, created_at` |
| `u-yq-chat` | `conversations` | 7 | `id, owner, target_type, target_id, title, temperature, created_at` |
| `u-yq-chat` | `messages` | 6 | `id, conv_id, role, content, attachment_name, created_at` |
| `u-yq-comm` | `posts` | 8 | `id, author, target_repo, title, body, likes, status, created_at` |
| `u-yq-comm` | `comments` | 5 | `id, post_id, author, content, created_at` |
| `u-yq-comm` | `follows` | 2 | `follower, followee` |
| `u-yq-comm` | `copyright_cases` | 8 | `id, reporter, target_repo, evidence, status, appeal_note, reviewer, updated_at` |
| `u-yq-datasets` | `datasets` | 15 | `repo_id, org, name, summary, readme, format, configs, license` |
| `u-yq-datasets` | `gating_requests` | 5 | `repo_id, username, status, agreed, created_at` |
| `u-yq-datasets` | `entitlements` | 4 | `repo_id, username, order_id, granted_at` |
| `u-yq-datasets` | `entitlement_revocations` | 2 | `order_id, revoked_at` |
| `u-yq-datasets` | `entitlements_mig_new` | 4 | `repo_id, username, order_id, granted_at` |
| `u-yq-docs` | `articles` | 4 | `slug, category, title, content` |
| `u-yq-flow` | `agents` | 11 | `id, owner, org, name, model_id, skills_json, tools_json, system_prompt` |
| `u-yq-flow` | `traces` | 9 | `id, agent_id, actor, user_input, tool_calls_json, output, status, error_msg` |
| `u-yq-idp` | `oauth_accounts` | 6 | `id, provider, provider_uid, login, email, display_name` |
| `u-yq-idp` | `oauth_codes` | 5 | `code, provider, account_id, redirect_uri, created_at` |
| `u-yq-idp` | `emails` | 6 | `id, recipient, sender, subject, body, created_at` |
| `u-yq-infer` | `endpoints` | 11 | `id, owner, name, model_id, api_key_hash, api_key_prefix, replicas, status` |
| `u-yq-infer` | `call_logs` | 7 | `id, endpoint_id, model_id, prompt_tokens, completion_tokens, latency_ms, created_at` |
| `u-yq-infer` | `usage_outbox` | 8 | `inference_id, username, endpoint_id, units, status, attempts, last_error, created_at` |
| `u-yq-jobs` | `jobs` | 11 | `id, owner, job_type, model_id, status, log, artifact_name, artifact_sha256` |
| `u-yq-models` | `models` | 16 | `repo_id, org, name, summary, readme, task, license, visibility` |
| `u-yq-models` | `model_files` | 6 | `repo_id, version, filename, storage_key, size_bytes, sha256` |
| `u-yq-models` | `gating_requests` | 7 | `id, repo_id, username, reason, status, agreed, created_at` |
| `u-yq-models` | `entitlements` | 4 | `repo_id, username, order_id, granted_at` |
| `u-yq-models` | `entitlement_revocations` | 2 | `order_id, revoked_at` |
| `u-yq-models` | `entitlements_mig_new` | 4 | `repo_id, username, order_id, granted_at` |
| `u-yq-notebook` | `instances` | 9 | `id, owner, name, image, spec, model_ref, status, shared` |
| `u-yq-notebook` | `executions` | 7 | `id, instance_id, code, stdout, stderr, exit_code, executed_at` |
| `u-yq-notify` | `notifications` | 6 | `id, recipient, kind, content, is_read, created_at` |
| `u-yq-notify` | `notification_outbox` | 12 | `id, notification_id, topic, title, message, status, attempt_count, next_retry_at` |
| `u-yq-notify` | `messages` | 6 | `id, sender, recipient, subject, body, created_at` |
| `u-yq-oa` | `employees` | 6 | `emp_no, username, name, dept, title, email` |
| `u-yq-oa` | `tickets` | 8 | `id, applicant, category, title, detail, status, approver, updated_at` |
| `u-yq-ops` | `node_health` | 5 | `host, zone, status, latency_ms, checked_at` |
| `u-yq-portal` | `announcements` | 6 | `id, title, summary, target_sub, target_path, created_at` |
| `u-yq-rank` | `rank_runs` | 11 | `id, owner, model_id, dataset_id, track, status, score, avg_latency_ms` |
| `u-yq-search` | `sync_meta` | 3 | `source, doc_id, fingerprint` |
| `u-yq-search` | `search_stats` | 3 | `day, queries, hits` |
| `u-yq-share` | `links` | 7 | `code, owner, target_type, target_id, permission, clicks, created_at` |
| `u-yq-skills` | `skills` | 11 | `slug, name, author, version, category, description, manifest_json, review_status` |
| `u-yq-spaces` | `spaces` | 14 | `slug, owner, title, description, sdk, hardware, visibility, status` |
| `u-yq-sso` | `users` | 10 | `id, username, email, phone, password_hash, role, email_verified, mfa_enabled` |
| `u-yq-sso` | `orgs` | 5 | `id, slug, name, description, created_at` |
| `u-yq-sso` | `org_members` | 3 | `org_slug, user_id, role` |
| `u-yq-sso` | `sessions` | 6 | `sid, user_id, device, ip, created_at, expires_at` |
| `u-yq-sso` | `auth_codes` | 8 | `code, client_id, user_id, sso_sid, redirect_uri, scope, code_challenge, expires_at` |
| `u-yq-sso` | `access_tokens` | 10 | `id, user_id, name, token_hash, token_prefix, scope, target_repo, expires_at` |
| `u-yq-sso` | `oauth_links` | 3 | `provider, provider_uid, user_id` |
| `u-yq-sso` | `verification_tokens` | 5 | `token, user_id, purpose, expires_at, used` |
| `u-yq-storage` | `objects` | 7 | `bucket, obj_key, sha256, size_bytes, owner, updated_at, status` |
| `u-yq-storage` | `uploads` | 6 | `upload_id, bucket, obj_key, owner, total_parts, created_at` |
| `u-yq-storage` | `upload_parts` | 3 | `upload_id, part, sha256` |
| `u-yq-storage` | `catalog_init_state` | 1 | `id` |
| `u-yq-webhook` | `hooks` | 7 | `id, owner, event_type, target_url, secret, active, created_at` |
| `u-yq-webhook` | `deliveries` | 6 | `id, hook_id, event_type, payload_json, http_status, delivered_at` |
| `u-yq-wiki` | `pages` | 4 | `slug, dept, title, body` |
