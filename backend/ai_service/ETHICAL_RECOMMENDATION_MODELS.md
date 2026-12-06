# Ethical recommendation models

The implementation is in `app/ethical_recommenders.py` and is exposed through
`POST /api/v1/recommendations/rank`. It is designed to work with the local
banded recommender, JEPA and RL/attention notebooks without allowing any
learned model to bypass policy controls.

## Model 1: constrained banded attention ranker

Each candidate has approved feature groups `x_g`. Every bootstrap member `m`
computes group attention and a relevance score:

```
a_g = softmax(q_m,g · x_g / τ)
s_m(x) = Σ_g a_g (w_m,g · x_g)
R(x) = mean_m sigmoid(s_m)
U(x) = R(x) + α std_m(s_m) + ν novelty + δ diversity
       - ρ risk - φ fatigue
```

The standard implementation uses eight members. High ensemble variance creates
bounded exploration, not increased persuasion. Items with excessive risk are
sent to review; repetitive authors/segments are cooled down or replaced with
exploration candidates.

This serves:

- posts: relationship, content type, freshness, author trust and media;
- marketplace: product relevance, price/value, seller trust, inventory and
  category diversity;
- communities and gyms: distance, activity fit, access, safety and capacity;
- routines: goal fit, schedule fit, difficulty, recovery load and novelty.

## Model 2: overlapping segment classifier

The classifier is multi-label rather than mutually exclusive:

```
P(segment k | z) = sigmoid(cos(z, prototype_k) / τ + b_k)
```

An item may therefore be classified as `fitness + beginner + local`, or
`marketplace + nutrition + sponsored`. The serving response includes selected
segments, all probabilities, and every selected overlap pair. Segment labels
are used for diversity and safety controls, never to infer protected identity.

## Model 3: counterfactual trajectory model

For a proposed sequence of recommendation actions `a_t`, the model rolls out a
bounded state containing benefit, fatigue, diversity, trust and autonomy:

```
s_(t+1) = clip(T s_t + B a_t, 0, 1)
Δ = mean(proposed states) - mean(neutral states)
```

It reports expected benefit, expected harm, overfit, and room for change. A
trajectory is not accepted merely because it raises clicks. Increased fatigue,
reduced autonomy, or narrow short-term gains cause a tactic change or stop.

## Model 4: governance controller

The controller enforces hard limits after ranking and simulation:

- acceptable reach: default `<= 35%` of a recent recommendation window;
- exploration zone: `35%–60%`, where alternatives are mixed in;
- non-acceptable reach: `> 60%`, which stops the tactic;
- overfit threshold: `0.25`, requiring a fresh holdout and reduced repetition;
- risk threshold: `0.35`, requiring review;
- stop threshold: `0.45` expected harm.

The result is one of `allow`, `explore`, `change`, or `stop`, with reasons and a
remedy suggestion. The controller must be applied to paid, organic, and
platform-owned content equally.

## Regulation and user rights

The service must not use protected attributes or inferred sensitive traits for
ranking. It must not optimize for compulsive use, political persuasion,
concealed sponsorship, medical claims, or a hidden platform agenda. Users need
controls to select goals, mute topics/sellers, reset recommendations, and see
why an item was shown. Sponsored or regulated content still passes the existing
policy engine and moderation pipeline.

For production promotion, evaluate each model on a time-based holdout with
calibration, subgroup error checks where legally appropriate, exposure caps,
complaint rate, opt-out rate, seller/creator concentration, and adverse-event
signals. Do not promote a model because CTR alone improved.

## Audio-derived design principles

The two supplied recordings reinforce five implementation rules:

1. **Find the real bottleneck.** Improving clicks, one creator, or one product
   while starving diversity, safety, or smaller participants is not progress.
   The controller therefore exposes `max_min_exposure`, a deterministic
   water-filling allocation that prevents the largest demand from taking the
   whole exposure budget.
2. **Optimize ecosystem health, not the next pixel.** Immediate clicks are a
   surface signal. The trajectory model compares proposed sequences with a
   neutral baseline and tracks fatigue, diversity, trust, and autonomy.
3. **Question defaults safely.** Exploration is bounded by uncertainty,
   exposure caps, and a rollback path. Novelty is tested in small holdout
   slices; it is not injected indiscriminately into every user feed.
4. **Use targeted universalism.** The universal goal is a useful, safe,
   diverse experience. Targeted support may repair measurable access or
   exposure gaps, but it must not create permanent ranked classes or use
   protected traits as hidden features.
5. **Preserve power from and power to.** People can understand, mute, reset,
   or opt out of recommendations. Creators, sellers, gyms, and communities
   receive explanations and appeal paths rather than being silently starved by
   an opaque score.

These are design inputs, not instructions to manipulate users or to reproduce
the hierarchies criticized in the recordings.
