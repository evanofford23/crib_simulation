# Which Cards Win at Crib?

### Simulating two-player cribbage hands in R to find the ranks that travel with the biggest scores

---

## Introduction

If you've played the classic game of cribbage before, you probably have a good feel for which cards score the most points. 5s are gold, 7s and 8s always combine nicely, and a hand full of aces and face cards will have you scoring 19. I wanted to check the numbers: **which ranks show up in the hands and cribs that score the most points?**

To answer this, I built a simulator in R that plays out a hand of a two-player game, ignoring pegging:

1. **Deal.** A shuffled 52-card deck deals 6 cards to each player.
2. **Discard.** Each player keeps the 4 cards that give the highest *expected* hand score, averaged over the starter cards that could still be cut. The 2 discards go to the crib, and the starter card is cut.
3. **Score.** Both hands and the crib are counted with the starter: fifteens, pairs, runs, flushes and matching jacks.
4. **Repeat.** The simulation plays thousands of deals, half with each player holding the crib.

### How a rank gets its score

The question is which ranks are "best," so I defined best simply: **a rank's score is the average score of every hand (or crib) it appeared in.** If a 5 is in a hand that counts 12, the 5 gets credit for those 12 points, and so do the other three cards.

This shares credit for the whole hand. A card doesn't have to make the points itself to get the credit; it just has to be in good hands. A rank that keeps showing up in high-scoring hands across many different combinations is, by this measure, a great card to hold. This is the `rank_stats()` function in [`R/crib_sim.R`](R/crib_sim.R), and it returns two numbers per rank:

| Column | Meaning |
|---|---|
| `hand_all_avg` | Average score of kept hands (both players pooled) containing the rank |
| `crib_all_avg` | Average score of cribs containing the rank |

I considered two other ways to give credit: splitting each scoring combination between the cards that made it, and a counterfactual "points added" measure that compares a hand with and without a card. Both answer a slightly different question ("what did this card earn?" rather than "what kind of hand scores is this card apart of?").

**Simulation settings:** 2000 deals per seat (4000 total), with discards chosen by averaging over 15 sampled starter cards. Seed `2026`.

---

## Results

Across all deals, the average kept hand scored 8.18 points and the average crib scored 4.53.

### In the hand

![Average kept-hand score by rank](figures/fig1_hand_by_rank.png)

As expected, the 5 is in a league of its own. Hands holding a 5 averaged **9.45** points, about 1.3 points above the average hand and more than a full point ahead of the next-best rank. Behind it the field is tight: the 6 and 7 are the only other ranks above average, with the 3, 4 and 8 just below it. The 10-value cards sit in the lower middle; jacks and queens edge out 10s and kings, likely helped by matching-jack points. At the bottom are the 9, the 2 and especially the ace, whose hands averaged more than a point below the 6's and over two points below the 5's. The 9 being this low is surprising, as it seemingly has good synergy with the 6, 7 and 8. It's proof again that 5s run this game, as the 9 and ace are the two furthest from 5 apart from the 10s.

| Top 5 | Avg hand | | Bottom 5 | Avg hand |
|---|---|---|---|---|
| 5 | 9.45 | | 10 | 7.80 |
| 6 | 8.35 | | K | 7.75 |
| 7 | 8.28 | | 2 | 7.67 |
| 3 | 8.15 | | 9 | 7.58 |
| 4 | 8.12 | | A | 7.22 |

### In the crib

![Average crib score by rank](figures/fig2_crib_by_rank.png)

The 5's lead is even bigger in the crib. Cribs containing a 5 averaged **6.42** points, 42% more than the average crib, while every other rank falls between 3.8 and 4.7. The middle cards (8, 6, 7, 3) make up the next tier, and the 8 jumps from sixth in the hand to second in the crib. The 10-value cards move the other way: kings, queens and 10s are the three worst ranks in the crib, with the jack just ahead of them.

| Top 5 | Avg crib | | Bottom 5 | Avg crib |
|---|---|---|---|---|
| 5 | 6.42 | | J | 4.34 |
| 8 | 4.73 | | A | 4.24 |
| 6 | 4.71 | | 10 | 4.05 |
| 7 | 4.67 | | Q | 3.92 |
| 3 | 4.62 | | K | 3.78 |

Note that in this simulation **nobody plays for the crib.** Both players choose their discards only to maximize the points of their own hand. In real play, ranks that a hand rarely gives up (like 5s) would be discarded more when it's that players crib, and less when it's not.

### Hand vs. crib

![Hand vs crib average by rank](figures/fig3_hand_vs_crib.png)

Only three ranks beat the average in both the hand and the crib: the 5, 6 and 7. The 8 and 3 are strong crib cards that land just under average in the hand. Everything else, including all four 10-value cards and the ace, sits below average in both, though the face cards hold up much better in the hand than in the crib.

---

## Experiment: a deck with no 5s

The 5 dominates crib scoring because it combines with every 10-value card (10, J, Q, K) for fifteen, and 16 of the 52 cards are worth 10. So what happens to the other ranks once that partner is gone?

I reran the identical simulation (same number of deals, same seed) with all four 5s removed from the deck. The players know the deck is short, so their discard choices adjust to the 48 remaining cards. In the code this is a single argument: `simulate_crib(..., exclude_ranks = 5)`.

![Change in average score per rank after removing the 5s](figures/fig4_no5_change.png)

Without 5s, the average kept hand dropped from 8.18 to **7.40** (about 10%) and the average crib from 4.53 to **4.00** (about 12%).

Taking the 5s out does more than remove the best card. It changes which cards work well together, rewarding the 7-8-9 group, which never needed the 5, and punishing the face cards, which depended on it most.

---

## Limitations

- **Hand selection effect.** Kept hands are chosen *because* they score well, so ranks the discard logic tends to hold onto look stronger in the hand results.
- **Crib built without intent.** As covered above, no player discards to help their own crib or hurt the opponent's.
- **The starter isn't counted as a member of the hand.** A 5 cut as the starter boosts the hand, but the credit goes to the four held cards, not to the 5. This was chosen because the starter card is random.
- **Whole-hand credit.** By design, a rank gets credit for points made by other cards in the same hand.
- **No pegging.** Pegging is a big part of real crib and rewards different cards (low cards especially).
- **Sampled starters.** Discards are chosen using 15 sampled starters rather than all 46, which makes players slightly imperfect.

## Next steps

- Discard logic that plays for (or against) the crib depending on who deals
- A "points added" version that measures what each card contributes on its own
- Adding pegging

---

## Repository

```
├── README.md
├── analysis.R          # runs both simulations, writes results/ and figures/
├── R/
│   └── crib_sim.R      # simulator and scoring functions
├── results/            # rank tables and summaries as CSV
└── figures/            # plots used above
```

**To reproduce:** open the project folder in R, then run `source("analysis.R")`. The only package needed is `ggplot2`.
```r
source("R/crib_sim.R")
out <- simulate_crib(n = 2000, starter_sample = 15)
out$summary   # dealer vs. non-dealer points per deal
out$ranks     # average hand / crib score by rank
```
