# WiseSell twelve-agent, multilingual social-commerce architecture

## Product commitments

WiseSell is designed around twelve interrelated specialist agents, coordinated through a supervisor and explicit handoffs. The first Ethiopian-language set is:

| Code | Language | Native name |
|---|---|---|
| am | Amharic | አማርኛ |
| om | Afaan Oromo | Afaan Oromoo |
| ti | Tigrinya | ትግርኛ |
| so | Somali | Soomaali |
| aa | Afar | Qafar |

These are the initial product language targets. Do not silently substitute English or another language when confidence is low. Preserve the original customer message, detect or accept an explicit language preference, and ask for clarification or offer a human handoff when the language cannot be handled reliably. Product copy, order notices, safety messages and consent prompts need human-reviewed translations before production.

## Twelve interrelated agents

1. **Buyer Concierge Agent** — buyer discovery, product questions, multilingual assistance and customer care. Handoffs: Catalog & Merchandising, Orders & Fulfillment, Insights, Quality & Trust.
2. **Seller Growth Agent** — seller onboarding, store guidance, growth plans and seller support. Handoffs: Catalog & Merchandising, Social Commerce, Insights, Quality & Trust.
3. **Catalog & Merchandising Agent** — product data quality, descriptions, pricing guidance and catalog discovery. Handoffs: Seller Growth, Social Commerce, Buyer Concierge.
4. **Social Commerce Agent** — channel-aware content, campaign planning, publishing workflows and engagement handoffs. Handoffs: Catalog & Merchandising, Seller Growth, Buyer Concierge, Insights, Quality & Trust.
5. **Orders & Fulfillment Agent** — order status assistance, payment-state explanations, delivery coordination and exception escalation. Handoffs: Buyer Concierge, Seller Growth, Insights, Quality & Trust.
6. **Insights, Quality & Trust Agent** — business analytics, quality checks, fraud/safety signals and human escalation. Handoffs to any specialist when the issue crosses a domain boundary.
7. **Digital Marketing Agent** — digital growth strategy, audience segmentation, channel mix, campaign planning and cross-channel performance coordination. Handoffs: Seller Growth, Social Media Marketing, Content Marketing, SEO, Insights/Quality/Trust.
8. **Social Media Marketing Agent** — platform-specific social strategies, publishing calendars, community engagement and social campaign optimization across connected channels. Handoffs: Social Commerce, Digital Marketing, Content Marketing, Catalog & Merchandising, Insights/Quality/Trust.
9. **Content Marketing Agent** — content strategy, product storytelling, campaign copy briefs, editorial calendars and multilingual content workflows. Handoffs: Catalog & Merchandising, Social Media Marketing, Digital Marketing, SEO, Seller Growth.
10. **SEO Agent** — keyword research, search intent mapping, on-page SEO recommendations, technical SEO checks and organic-search performance insights. Handoffs: Content Marketing, Catalog & Merchandising, Digital Marketing, Insights/Quality/Trust.
11. **Video Marketing Agent** — video-first marketing strategy, short-form and long-form concepts, scripts, storyboards, production briefs, platform formatting and video campaign performance coordination. Handoffs: Content Marketing, Social Media Marketing, Digital Marketing, SEO, Catalog & Merchandising, Insights/Quality/Trust.
12. **Audio Marketing Agent** — audio-first marketing strategy, podcast and audio-ad concepts, voice scripts, multilingual narration briefs, sonic-brand guidance and audio campaign performance coordination. Handoffs: Content Marketing, Digital Marketing, Social Media Marketing, Video Marketing, Insights/Quality/Trust.

### Shared orchestration rules

- One supervisor owns conversation/session context, language preference, task classification and handoff history.
- Specialists receive only the minimum customer, seller, order or product data required for their task.
- Every handoff carries a structured task, language code, source channel, relevant entity IDs, prior action summary and expected next action.
- External actions (publishing, messaging customers, changing orders, issuing refunds, changing prices or spending ad budget) require explicit authorization and platform/business permissions. Require human approval for consequential or irreversible actions.
- Payment truth comes from verified provider events and trusted backend state, never an agent's inference or a chat message.
- Seller/customer permissions and Firebase security rules remain authoritative; agents cannot bypass them.
- Record tool/action audit events, model/version metadata, consent, language, channel and human overrides. Do not store unnecessary sensitive message content.
- Escalate uncertain translation, payment disputes, suspected fraud, safety threats and low-confidence advice to a human.

## Video and audio marketing workflows

The Video Marketing Agent prepares channel-aware video concepts, scripts, storyboards, shot lists, captions/subtitles briefs and production requirements for short-form and long-form campaigns. The Audio Marketing Agent prepares podcast and audio-ad concepts, voice-over scripts, narration/localization briefs and sonic-brand recommendations. They coordinate with Content Marketing for message consistency, Social Media Marketing for distribution plans, Digital Marketing for campaign goals and SEO for discoverability. Publishing, media generation, rights clearance, paid promotion and performance measurement require separate approved tools, licenses, platform connections and human review; agent registration alone does not provide those capabilities.

## Social channels in scope

All eight channels are first-class product targets. The registry currently reports `connection_required`; that is deliberate and does not claim that accounts or API permissions have already been connected.

| Channel | Intended WiseSell workflows | Integration requirements before production |
|---|---|---|
| WhatsApp | Buyer/seller support, catalog links, order notifications, opt-in messaging | Meta WhatsApp Business Platform account, phone-number registration, approved templates where required, webhook verification and consent |
| Telegram | Store bot, product discovery, support and order updates | Bot token, webhook, bot command design and user initiation/consent |
| TikTok | Product-focused short-video campaigns, creator workflows and engagement handoff | Eligible TikTok developer/business access, approved products/scopes and applicable commerce/marketing APIs |
| Facebook | Pages, Messenger support, catalog and campaign workflows | Meta app, Page authorization, required permissions/app review and webhook subscriptions |
| Instagram | Professional account messaging, content/campaign workflows and product discovery | Eligible professional account, Meta permissions, app review and supported messaging/content APIs |
| X (Twitter) | Customer care, publishing and brand listening where permitted | X developer project, paid/approved API access as applicable, OAuth scopes and rate-limit controls |
| LinkedIn | Company-page publishing, B2B seller outreach workflows and analytics where permitted | LinkedIn developer app, organization authorization and approved product permissions |
| YouTube | Video campaign planning, upload/publishing and channel analytics | Google Cloud project, YouTube Data API enablement, OAuth consent and quota management |

### Integration architecture

Use a provider-neutral channel adapter interface with per-platform adapters. Keep OAuth tokens and webhook secrets server-side in managed secrets or encrypted credential storage. Each connection must be tenant-scoped to the seller/business, revocable, least-privilege and auditable. Normalize inbound events into a common envelope containing channel, external account ID, sender ID, message/event ID, timestamp, language, consent state and payload reference. Normalize outbound requests with idempotency keys, policy checks, rate limits and provider response IDs.

Do not scrape platforms, collect passwords, or simulate user sessions. Use official platform APIs and comply with platform policies, messaging windows, content rules, data-retention requirements and rate limits. Platform permissions and product availability change; re-check current provider documentation before implementation and app review.

## Current implementation status

- Added a typed server-side registry for twelve agents, five language codes and eight social channels, including dedicated Digital Marketing, Social Media Marketing, Content Marketing, SEO, Video Marketing and Audio Marketing specialists.
- Added authenticated, App Check-enforced callable endpoints:
  - `getWiseSellAgentWorkspace` returns the architecture registry.
  - `routeWiseSellTask` returns a deterministic specialist handoff sequence for a declared task and supported language, including six dedicated marketing task routes.
- These endpoints are a workflow/configuration foundation. They do not yet run an LLM, translate text, autonomously converse, publish social posts, send messages or connect external accounts.
- No social OAuth credentials, provider webhooks or platform app reviews have been configured.
- Next implementation stages: connect an approved AI model runtime; add multilingual language detection and reviewed translation evaluation; build tenant-scoped OAuth connection management; implement provider adapters one by one; add webhook/event processing, consent management, audit logs and integration tests.

## Validation checklist

- Native-script and transliteration tests for all five languages.
- Mixed-language, code-switching, dialect and low-confidence handling.
- Human-reviewed terminology for prices, stock, payments, delivery, refunds and safety.
- Handoff continuity across all twelve agents without losing language/channel context.
- Tenant isolation and permission checks for every social account.
- Webhook signature verification, replay protection, idempotency, retries and dead-letter handling.
- Provider rate limits, revoked tokens, expired tokens, API outages and app-review restrictions.
- Explicit consent and opt-out tests for outbound messaging.
