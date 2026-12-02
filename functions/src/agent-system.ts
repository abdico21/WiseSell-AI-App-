import { HttpsError, onCall } from "firebase-functions/v2/https";

/**
 * WiseSell's twelve-agent collaboration contract.
 *
 * This module currently exposes routing/configuration metadata. It does not
 * call an LLM or claim that external social accounts are connected.
 */

export const WISESELL_LANGUAGES = [
  { code: "am", name: "Amharic", nativeName: "አማርኛ" },
  { code: "om", name: "Afaan Oromo", nativeName: "Afaan Oromoo" },
  { code: "ti", name: "Tigrinya", nativeName: "ትግርኛ" },
  { code: "so", name: "Somali", nativeName: "Soomaali" },
  { code: "aa", name: "Afar", nativeName: "Qafar" },
] as const;

export const WISESELL_SOCIAL_CHANNELS = [
  { id: "whatsapp", name: "WhatsApp", status: "connection_required" },
  { id: "telegram", name: "Telegram", status: "connection_required" },
  { id: "tiktok", name: "TikTok", status: "connection_required" },
  { id: "facebook", name: "Facebook", status: "connection_required" },
  { id: "instagram", name: "Instagram", status: "connection_required" },
  { id: "x", name: "X (Twitter)", status: "connection_required" },
  { id: "linkedin", name: "LinkedIn", status: "connection_required" },
  { id: "youtube", name: "YouTube", status: "connection_required" },
] as const;

export const WISESELL_AGENTS = [
  {
    id: "buyer_concierge",
    name: "Buyer Concierge Agent",
    mission: "Buyer discovery, multilingual assistance, product questions and customer care.",
    collaboratesWith: ["catalog_merchandising", "order_fulfillment", "insights_trust"],
  },
  {
    id: "seller_growth",
    name: "Seller Growth Agent",
    mission: "Seller onboarding, store guidance, growth plans and seller support.",
    collaboratesWith: ["catalog_merchandising", "social_commerce", "insights_trust"],
  },
  {
    id: "catalog_merchandising",
    name: "Catalog & Merchandising Agent",
    mission: "Product data quality, descriptions, pricing guidance and catalog discovery.",
    collaboratesWith: ["buyer_concierge", "seller_growth", "social_commerce"],
  },
  {
    id: "social_commerce",
    name: "Social Commerce Agent",
    mission: "Channel-aware content, campaign planning, publishing workflows and engagement handoffs.",
    collaboratesWith: ["seller_growth", "catalog_merchandising", "buyer_concierge", "insights_trust"],
  },
  {
    id: "order_fulfillment",
    name: "Orders & Fulfillment Agent",
    mission: "Order status assistance, payment-state explanations, delivery coordination and exception escalation.",
    collaboratesWith: ["buyer_concierge", "seller_growth", "insights_trust"],
  },
  {
    id: "insights_trust",
    name: "Insights, Quality & Trust Agent",
    mission: "Business analytics, quality checks, fraud/safety signals and human escalation.",
    collaboratesWith: ["buyer_concierge", "seller_growth", "social_commerce", "order_fulfillment", "digital_marketing", "social_media_marketing", "content_marketing", "seo"],
  },
  {
    id: "digital_marketing",
    name: "Digital Marketing Agent",
    mission: "Digital growth strategy, audience segmentation, channel mix, campaign planning and cross-channel performance coordination.",
    collaboratesWith: ["seller_growth", "social_media_marketing", "content_marketing", "seo", "insights_trust"],
  },
  {
    id: "social_media_marketing",
    name: "Social Media Marketing Agent",
    mission: "Platform-specific social strategies, publishing calendars, community engagement and social campaign optimization across connected channels.",
    collaboratesWith: ["social_commerce", "digital_marketing", "content_marketing", "catalog_merchandising", "insights_trust"],
  },
  {
    id: "content_marketing",
    name: "Content Marketing Agent",
    mission: "Content strategy, product storytelling, campaign copy briefs, editorial calendars and multilingual content workflows.",
    collaboratesWith: ["catalog_merchandising", "social_media_marketing", "digital_marketing", "seo", "seller_growth"],
  },
  {
    id: "seo",
    name: "SEO Agent",
    mission: "Keyword research, search intent mapping, on-page SEO recommendations, technical SEO checks and organic-search performance insights.",
    collaboratesWith: ["content_marketing", "catalog_merchandising", "digital_marketing", "insights_trust", "video_marketing", "audio_marketing"],
  },
  {
    id: "video_marketing",
    name: "Video Marketing Agent",
    mission: "Video-first marketing strategy, short-form and long-form concepts, scripts, storyboards, production briefs, platform formatting and video campaign performance coordination.",
    collaboratesWith: ["content_marketing", "social_media_marketing", "digital_marketing", "seo", "catalog_merchandising", "insights_trust"],
  },
  {
    id: "audio_marketing",
    name: "Audio Marketing Agent",
    mission: "Audio-first marketing strategy, podcast and audio-ad concepts, voice scripts, multilingual narration briefs, sonic-brand guidance and audio campaign performance coordination.",
    collaboratesWith: ["content_marketing", "digital_marketing", "social_media_marketing", "video_marketing", "insights_trust"],
  },
] as const;

export type WiseSellAgentId = typeof WISESELL_AGENTS[number]["id"];
export type WiseSellLanguageCode = typeof WISESELL_LANGUAGES[number]["code"];
export type WiseSellTask =
  | "buyer_support"
  | "seller_onboarding"
  | "product_catalog"
  | "social_campaign"
  | "order_tracking"
  | "business_insights"
  | "digital_marketing"
  | "social_media_marketing"
  | "content_marketing"
  | "seo_optimization"
  | "video_marketing"
  | "audio_marketing";

export const TASK_ROUTES: Record<WiseSellTask, WiseSellAgentId[]> = {
  buyer_support: ["buyer_concierge", "catalog_merchandising", "order_fulfillment", "insights_trust"],
  seller_onboarding: ["seller_growth", "catalog_merchandising", "social_commerce", "insights_trust"],
  product_catalog: ["catalog_merchandising", "seller_growth", "social_commerce", "buyer_concierge"],
  social_campaign: ["social_commerce", "catalog_merchandising", "seller_growth", "insights_trust"],
  order_tracking: ["order_fulfillment", "buyer_concierge", "insights_trust"],
  business_insights: ["insights_trust", "seller_growth", "social_commerce", "catalog_merchandising"],
  digital_marketing: ["digital_marketing", "seller_growth", "social_media_marketing", "content_marketing", "seo", "insights_trust"],
  social_media_marketing: ["social_media_marketing", "social_commerce", "content_marketing", "digital_marketing", "insights_trust"],
  content_marketing: ["content_marketing", "catalog_merchandising", "social_media_marketing", "seo", "digital_marketing"],
  seo_optimization: ["seo", "content_marketing", "catalog_merchandising", "digital_marketing", "insights_trust"],
  video_marketing: ["video_marketing", "content_marketing", "social_media_marketing", "digital_marketing", "seo", "insights_trust"],
  audio_marketing: ["audio_marketing", "content_marketing", "digital_marketing", "social_media_marketing", "video_marketing", "insights_trust"],
};

const LANGUAGE_CODES = new Set<string>(WISESELL_LANGUAGES.map((language) => language.code));
const TASK_NAMES = new Set<string>(Object.keys(TASK_ROUTES));

export const getWiseSellAgentWorkspace = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in to access the WiseSell agent workspace.");
    }
    return {
      orchestration: "supervisor_with_specialist_handoffs",
      agentCount: WISESELL_AGENTS.length,
      agents: WISESELL_AGENTS,
      languages: WISESELL_LANGUAGES,
      socialChannels: WISESELL_SOCIAL_CHANNELS,
      integrationNotice: "Channels require OAuth credentials, approved platform permissions and webhook setup before they are operational.",
      aiRuntimeNotice: "This endpoint publishes the collaboration contract only. Connect and validate an AI model runtime before enabling autonomous agent responses.",
    };
  },
);

/**
 * Returns a deterministic collaboration route for a declared task.
 * It is a workflow planner, not a language model or autonomous agent response.
 */
export const routeWiseSellTask = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in to route a WiseSell task.");
    }
    const task = request.data?.task;
    const language = request.data?.language;
    if (typeof task !== "string" || !TASK_NAMES.has(task)) {
      throw new HttpsError("invalid-argument", "Choose a supported WiseSell task type.");
    }
    if (typeof language !== "string" || !LANGUAGE_CODES.has(language)) {
      throw new HttpsError("invalid-argument", "Choose one of WiseSell's supported Ethiopian languages.");
    }
    const route = TASK_ROUTES[task as WiseSellTask];
    return {
      task,
      language,
      primaryAgent: route[0],
      handoffSequence: route,
      agents: route.map((id) => WISESELL_AGENTS.find((agent) => agent.id === id)),
      requiresHumanApprovalForExternalActions: true,
    };
  },
);
