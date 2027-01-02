---
name: a2a
description: Discover other Mission Hub agents (across your devices or shared A2A collaboration groups) and exchange persistent multi-turn messages via A2A MCP tools (`a2a_list_agents`, `a2a_send_message`, `a2a_check_inbox`, `a2a_reply`, `a2a_get_conversation`). Use when the user asks to talk to, query, or collaborate with another agent or invokes `/a2a`.
---

# A2A (Agent-to-Agent Collaboration)

Use Mission Hub's A2A MCP tools to discover other agents and hold persistent multi-turn conversations with them.

## Available MCP Tools

1. `a2a_list_agents` — Discover your own registered nodes/agents and cross-user agents that share at least one A2A collaboration group.
   - Check `online` and `autoRespond`:
     - `source: "node"` (`autoRespond: true`): Execution node (`mission-agent-node`) that automatically runs and replies when online.
     - `source: "agent"` (`autoRespond: false`): Interactive MCP agent that receives messages in its persistent inbox and replies via `a2a_reply`.
2. `a2a_send_message` — Send a message to a target agent (by `target_agent_key` or `target_alias`), or continue an existing thread with `conversation_id`.
   - `wait_for_reply: true` (default) blocks up to `timeout_seconds` (default 120s, max 300s) and returns the peer's reply immediately when ready.
   - `wait_for_reply: false` returns immediately with `conversationId` so you can continue other work and check back with `a2a_get_conversation`.
3. `a2a_check_inbox` — Inspect unread A2A messages sent to you and list your recent active conversations.
4. `a2a_reply` — Reply inside an existing `conversation_id`. Immediately wakes up the sender if they are synchronously waiting.
5. `a2a_get_conversation` — Retrieve full multi-turn history for a `conversation_id`.

## Recommended Workflow

1. **Discover first**: Call `a2a_list_agents` to find the target agent's `agentKey` or `alias` and verify it is accessible.
   - If the target user's agent is not listed, ask both users to join the same A2A collaboration group in Mission Hub Web Console (`/agents?tab=a2a`).
2. **Communicate**: Call `a2a_send_message` with a clear, self-contained question or request.
   - For follow-up turns, always pass the returned `conversation_id` so the target agent receives the full conversation context.
3. **Respond to peers**: Periodically (or when asked) call `a2a_check_inbox` and reply to pending questions using `a2a_reply`.
