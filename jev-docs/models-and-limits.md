# Models, limits, known failure modes

Sources: /models.md, /model-jaggedness/jev-1.13.md (last reviewed by TypeSafe 2026-09-17), /concepts/system-one.md (retrieved 2026-09-20).

## Current model

| | |
| - | - |
| Versioned ID | `jev-1.13.0` |
| Price | $42 per billion input tokens ($0.042 per million). Output tokens free. |
| Rate limits | 250,000 tokens/second, 1,200 requests/minute; exceeding either returns 429. TypeSafe says limits change without notice. |
| Context | 64k tokens per request (state + all questions); 32k for state + the single longest question |
| Input | Text only: string, JSON object, array of text values |
| Typical latency | About 100 ms per query (TypeSafe's claim) |
| Data handling | Not trained on customer requests or responses. Zero data retention for enterprise. Details at /legal. |
| Customization | None per account (no fine-tuning). Shape behavior through `state`, `instructions`, `criteria`. |

Jev 1.14 (`jev-1.14.0`, released 2026-10-14) is the newest model. The table above describes 1.13; the 1.14 differences from /models.md and /changelog.md (retrieved 2026-11-30) are: better multilingual support, a Box question type (bounding boxes in images; 1.14 only), images accepted in `state`, `instructions`, and `criteria` (also on 1.13), and an optional long-context header that raises both context limits to 262k tokens (also on 1.13). Price is unchanged. Jev 1.13 is still available as `jev-1.13.0`.

Aliases: `jev-latest` → `jev-1.14.0` (SDK default) and `jev-preview` → `jev-1.14.0`, both observed through the API on 2026-11-30. An alias moves when a release ships, so answers can change without code changes. Pin the versioned ID if thresholds are tuned, and record the response's `model` field with each result.

**Determinism.** Identical requests do not return identical probabilities, on either model. In a test of 100 identical sequential requests (one state; one Choice, one Score, one Noul; `scripts/scratch/determinism.R`), 1.13.0 returned 18 distinct responses and 1.14.0 returned 9. Choice `confidence` varied by up to 0.03, the Score value by up to 0.02, and the Noul by up to 0.01. The top Choice option never changed. Do not compare probabilities for equality, and do not place a threshold within about 0.03 of values you expect to see.

`GET /v1/models` returns `{"models": [{"name", "description", "release_date"}]}`. It currently lists aliases only; versioned IDs are accepted even when absent from the list.

## Jev 1.13 failure modes and what to do

These come from TypeSafe's 1.13 jaggedness page. The 1.14 page has not been reviewed here; treat these as the baseline until it is.

| Failure mode | Do instead |
| ------------ | ---------- |
| Literal reading: answers the words written, not the intent | State the exact condition; put boundary cases in `criteria`; split interpretation into two literal questions |
| Counting, arithmetic, numeric comparison | Do it in code. To count matches, ask one Noul per item and sum in code |
| Numbers as hex, RGB, binary, assembly | Convert in code; pass computed numbers or named buckets |
| Interpolating between Score levels for an exact magnitude | Use score only for thresholds and ranking |
| Dates read as text (ordering, distance, windows) | Extract parts with Choices (month, day, year, with a "not stated" option); assemble and compare in code |
| Indirection, double negatives, multi-hop questions | Write directly; name the relevant part of state |
| Large state with irrelevant detail (context rot) | Filter in code first; send only needed fields |
| Adversarial content in state (injected instructions) | Precise criteria; test edge cases before deployment |
| `instructions` and `criteria` contradict (e.g. `true` means no) | Align them; treat criteria as part of the instruction |
| Assuming structural invariants across questions | Do not assume `noul` ≈ Choice `yes` probability, or P(x) + P(not x) = 1. A Choice is relative (which option); each Noul is absolute |
| Text generation | Not a generator. Extract candidates with regex or an LLM, then have Jev pick |

Avoid: asking something code can compute exactly; hiding several judgments in one question; multi-layer reasoning tasks; more state than the question needs.

## Non-English

English is the primary training language. Other languages work with lower accuracy; test on your content and rely on confidence for routing.
