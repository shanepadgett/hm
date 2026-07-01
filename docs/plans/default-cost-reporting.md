# Plan: Default Cost Reporting

## Goal

Build cost reporting into the agent by default so users can easily understand session cost, subscription value, and estimated full API spend.

## Motivation

Users may currently run the agent under subscriptions or bundled access, but subscriptions may change or disappear over time. The agent should make cost visible even when the user is not directly paying per API call today.

Clear cost reporting helps users:

- understand what a session would cost at full API pricing;
- compare subscription usage against equivalent API spend;
- identify expensive workflows;
- tune model choice, context size, tool usage, and agent behavior to reduce cost;
- make informed decisions if subscription pricing changes.

## Desired Behavior

1. Track token usage and estimated cost for each model call.
2. Show cumulative session cost by default.
3. Show both actual billed cost, when known, and estimated full API cost.
4. Make it clear when the user is on a subscription or bundled plan and the displayed API cost is an estimate.
5. Provide enough detail to understand what is driving cost without overwhelming the user.
6. Use current public API pricing tables where possible.
7. Treat cost visibility as a core agent feature, not an optional debugging mode.

## Initial Scope

Stub for now. Future work should define:

- pricing data model;
- provider/model pricing table updates;
- token accounting by request;
- session-level cost summary;
- per-turn or per-tool-call cost breakdown;
- UI placement;
- export/logging format;
- warnings or budget controls;
- model/context optimization recommendations.

## Cost Concepts

Potential categories to track:

- input tokens;
- output tokens;
- cached input tokens;
- reasoning tokens, where exposed;
- tool-call overhead;
- image/audio/video tokens, where applicable;
- embedding/reranking costs, if added later;
- provider-specific minimums or rounding rules.

## Reporting Ideas

Possible displays:

- current session estimated API cost;
- current turn estimated API cost;
- equivalent monthly/subscription value consumed;
- cost by model;
- cost by task phase;
- most expensive turns;
- projected cost before sending a large request;
- post-session summary.

## Open Questions

- Where should cost appear in the TUI/status bar/transcript?
- Should users be able to set soft or hard session budgets?
- How should pricing data be updated and versioned?
- How should subscription plans be represented without implying exact billing?
- Should the agent recommend cheaper model/context strategies automatically?
