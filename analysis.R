# =============================================================================
# analysis.R
# Runs the full-deck and no-5s simulations, saves the rank tables, and draws
# the figures used in the README. Run from the repo root.
# =============================================================================

library(ggplot2)
source("R/crib_sim.R")

dir.create("figures", showWarnings = FALSE)
dir.create("results", showWarnings = FALSE)

N_DEALS  <- 2000  # deals per seat -> 2 * N_DEALS deals per simulation
STARTERS <- 15    # starter cards sampled when choosing discards
SEED     <- 23

# --- Simulations -------------------------------------------------------------
set.seed(SEED)
full <- simulate_crib(n = N_DEALS, starter_sample = STARTERS)

set.seed(SEED)
no5 <- simulate_crib(n = N_DEALS, starter_sample = STARTERS, exclude_ranks = 5)

write.csv(full$ranks,   "results/ranks_full.csv",   row.names = FALSE)
write.csv(no5$ranks,    "results/ranks_no5.csv",    row.names = FALSE)
write.csv(full$summary, "results/summary_full.csv", row.names = FALSE)
write.csv(no5$summary,  "results/summary_no5.csv",  row.names = FALSE)

# Baselines: the average kept hand and the average crib across all deals
base_hand <- mean(c(full$results$you_hand, full$results$opp_hand))
base_crib <- mean(full$results$crib)
cat(sprintf("Average hand: %.2f   Average crib: %.2f\n", base_hand, base_crib))

# Ranked tables for the write-up
print(full$ranks[order(-full$ranks$hand_all_avg), c("rank", "hand_all_avg")])
print(full$ranks[order(-full$ranks$crib_all_avg), c("rank", "crib_all_avg")])

# --- Plot styling ------------------------------------------------------------
BLUE   <- "#257de0"
ORANGE <- "#f47230"
INK    <- "#191919"
INK_2  <- "#666666"
GRID   <- "#e7e7e7"

theme_crib <- theme_minimal(base_size = 12) +
  theme(
    plot.title         = element_text(colour = INK, face = "bold"),
    plot.subtitle      = element_text(colour = INK_2),
    axis.text          = element_text(colour = INK_2),
    axis.title         = element_text(colour = INK_2),
    panel.grid.major.x = element_blank(),
    panel.grid.minor   = element_blank(),
    panel.grid.major.y = element_line(colour = GRID, linewidth = 0.3),
    strip.text         = element_text(colour = INK, face = "bold"),
    plot.background    = element_rect(fill = "white", colour = NA)
  )

full$ranks$rank <- factor(full$ranks$rank, levels = RANK_LABELS)

save_fig <- function(file, w = 8, h = 4.5) {
  ggsave(file.path("figures", file), width = w, height = h, dpi = 200)
}

# --- Figure 1: average kept hand by rank -------------------------------------
ggplot(full$ranks, aes(rank, hand_all_avg)) +
  geom_col(fill = BLUE, width = 0.7) +
  geom_hline(yintercept = base_hand, linetype = "dashed", colour = INK_2) +
  annotate("text", x = 13.4, y = base_hand, label = "all hands",
           hjust = 1, vjust = -0.5, colour = INK_2, size = 3.3) +
  labs(title = "Average kept-hand score when each rank is held",
       subtitle = sprintf("%s simulated deals, both players' hands pooled",
                          format(2 * N_DEALS, big.mark = ",")),
       x = NULL, y = "Average hand points") +
  theme_crib
save_fig("fig1_hand_by_rank.png")

# --- Figure 2: average crib by rank ------------------------------------------
ggplot(full$ranks, aes(rank, crib_all_avg)) +
  geom_col(fill = BLUE, width = 0.7) +
  geom_hline(yintercept = base_crib, linetype = "dashed", colour = INK_2) +
  annotate("text", x = 13.4, y = base_crib, label = "all cribs",
           hjust = 1, vjust = -0.5, colour = INK_2, size = 3.3) +
  labs(title = "Average crib score when each rank is in the crib",
       subtitle = "Cribs are built from cards the hand-maximizing discard logic gave up",
       x = NULL, y = "Average crib points") +
  theme_crib
save_fig("fig2_crib_by_rank.png")

# --- Figure 3: hand vs. crib, one point per rank -----------------------------
ggplot(full$ranks, aes(hand_all_avg, crib_all_avg)) +
  geom_vline(xintercept = base_hand, linetype = "dashed", colour = "#c2c2c2") +
  geom_hline(yintercept = base_crib, linetype = "dashed", colour = "#c2c2c2") +
  geom_point(colour = BLUE, size = 3) +
  geom_text(aes(label = rank), vjust = -0.9, colour = INK, size = 3.6) +
  labs(title = "Which ranks travel with good hands and good cribs?",
       subtitle = "Dashed lines mark the overall averages",
       x = "Average hand points", y = "Average crib points") +
  theme_crib +
  theme(panel.grid.major.x = element_line(colour = GRID, linewidth = 0.3))
save_fig("fig3_hand_vs_crib.png", w = 7, h = 5.5)

# --- Figure 4: what changes when the 5s are removed --------------------------
cmp <- merge(full$ranks, no5$ranks, by = "rank", suffixes = c("_full", "_no5"))
change <- rbind(
  data.frame(rank = cmp$rank, panel = "Kept hand",
             diff = cmp$hand_all_avg_no5 - cmp$hand_all_avg_full),
  data.frame(rank = cmp$rank, panel = "Crib",
             diff = cmp$crib_all_avg_no5 - cmp$crib_all_avg_full)
)
change$rank  <- factor(change$rank, levels = RANK_LABELS)
change$panel <- factor(change$panel, levels = c("Kept hand", "Crib"))
change$dir   <- ifelse(change$diff >= 0, "Higher without 5s", "Lower without 5s")

ggplot(change, aes(rank, diff, fill = dir)) +
geom_hline(data = data.frame(
               panel = factor(c("Kept hand", "Crib"), levels = c("Kept hand", "Crib")),
               diff  = c(mean(c(no5$results$you_hand, no5$results$opp_hand)) - base_hand,
                         mean(no5$results$crib) - base_crib)),
             aes(yintercept = diff, linetype = "Average change"), colour = INK_2) +
  scale_linetype_manual(values = "dashed", name = NULL) +
  geom_col(width = 0.7) +
  geom_hline(yintercept = 0, colour = "#c2c2c2") +
  facet_wrap(~ panel, ncol = 1) +
  scale_fill_manual(values = c("Higher without 5s" = BLUE,
                               "Lower without 5s"  = ORANGE), name = NULL) +
  labs(title = "Change in average score per rank after removing the 5s",
       subtitle = "No-5s deck minus full deck, same number of deals and seed",
       x = NULL, y = "Change in average points") +
  theme_crib +
  theme(legend.position = "top", legend.justification = "left")
save_fig("fig4_no5_change.png", h = 6)

# Summary of overall scoring, full deck vs. no 5s
print(full$summary)
print(no5$summary)
cat(sprintf("No-5s average hand: %.2f   No-5s average crib: %.2f\n",
            mean(c(no5$results$you_hand, no5$results$opp_hand)),
            mean(no5$results$crib)))
