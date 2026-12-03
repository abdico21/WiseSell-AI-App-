const test = require("node:test");
const assert = require("node:assert/strict");
const {
  WISESELL_AGENTS,
  WISESELL_LANGUAGES,
  WISESELL_SOCIAL_CHANNELS,
  TASK_ROUTES,
  extractOpenAIOutputText,
} = require("../lib/agent-system.js");

test("registers exactly twelve uniquely identified agents", () => {
  assert.equal(WISESELL_AGENTS.length, 12);
  const ids = WISESELL_AGENTS.map((agent) => agent.id);
  assert.equal(new Set(ids).size, ids.length);
});

test("every agent collaboration reference resolves", () => {
  const ids = new Set(WISESELL_AGENTS.map((agent) => agent.id));
  for (const agent of WISESELL_AGENTS) {
    assert.ok(agent.name.length > 0, agent.id);
    assert.ok(agent.mission.length > 0, agent.id);
    for (const collaborator of agent.collaboratesWith) {
      assert.ok(ids.has(collaborator), `${agent.id} references unknown collaborator ${collaborator}`);
    }
  }
});

test("declares the five target Ethiopian language codes", () => {
  assert.deepEqual(
    WISESELL_LANGUAGES.map((language) => language.code),
    ["am", "om", "ti", "so", "aa"],
  );
});

test("declares all eight target social channels as requiring connection", () => {
  assert.deepEqual(
    WISESELL_SOCIAL_CHANNELS.map((channel) => channel.id),
    ["whatsapp", "telegram", "tiktok", "facebook", "instagram", "x", "linkedin", "youtube"],
  );
  assert.ok(WISESELL_SOCIAL_CHANNELS.every((channel) => channel.status === "connection_required"));
});

test("every declared task has a non-empty route of known agents", () => {
  const ids = new Set(WISESELL_AGENTS.map((agent) => agent.id));
  assert.equal(Object.keys(TASK_ROUTES).length, 12);
  for (const [task, route] of Object.entries(TASK_ROUTES)) {
    assert.ok(route.length > 0, task);
    assert.ok(route.every((id) => ids.has(id)), task);
  }
});

test("all twelve specialist agents can lead at least one task route", () => {
  const primaryAgents = new Set(Object.values(TASK_ROUTES).map((route) => route[0]));
  assert.deepEqual(
    [...primaryAgents].sort(),
    WISESELL_AGENTS.map((agent) => agent.id).sort(),
  );
});


test("extracts assistant text and ignores non-message response items", () => {
  const payload = { output: [
    { type: "reasoning", summary: "hidden" },
    { type: "message", content: [
      { type: "output_text", text: "WiseSell answer" },
      { type: "refusal", refusal: "not included" },
    ] },
    { type: "message", content: [{ type: "output_text", text: "continued" }] },
  ] };
  assert.equal(extractOpenAIOutputText(payload), "WiseSell answer\\ncontinued");
  assert.equal(extractOpenAIOutputText({ output: [] }), "");
  assert.equal(extractOpenAIOutputText(null), "");
});
