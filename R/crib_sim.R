# =============================================================================
# crib_sim.R
# Two-player crib (cribbage) hand simulator -- hand and crib counting only,
# no pegging.
#
# Cards are integers 1..52:
#   rank  = 1..13  (A = 1, 2..10, J = 11, Q = 12, K = 13)
#   suit  = 1..4
#   value = rank, with face cards counted as 10 (used for fifteens)
#
# Main entry point:
#   out <- simulate_crib(n = 2000, starter_sample = 15)
#   out$summary   # average points as dealer vs. non-dealer
#   out$ranks     # average hand / crib score when each rank is present
# =============================================================================

RANK_LABELS <- c("A", 2:10, "J", "Q", "K")

card_rank <- function(id) (id - 1) %% 13 + 1
card_suit <- function(id) (id - 1) %/% 13 + 1
card_val  <- function(id) pmin(card_rank(id), 10)

# Ranks of a set of cards as a sorted string, e.g. "5-5-10-11".
# Stored with each simulated deal so rank_stats() can see which ranks
# were in each hand and crib.
rank_str <- function(ids) paste(sort(card_rank(ids)), collapse = "-")

# All 31 non-empty subsets of 5 cards (31 x 5 matrix of 0/1), used to count 15s
SUBSETS5 <- as.matrix(expand.grid(rep(list(c(0, 1)), 5)))[-1, ]


# -----------------------------------------------------------------------------
# score_hand(): points for a 4-card hand (or crib) plus the starter
#   hand    : 4 card ids
#   starter : 1 card id
#   is_crib : in the crib, a flush only counts if all 5 cards match
# -----------------------------------------------------------------------------
score_hand <- function(hand, starter, is_crib = FALSE) {
  cards <- c(hand, starter)
  r <- card_rank(cards)
  v <- card_val(cards)
  pts <- 0

  # Fifteens: 2 points for every combination summing to 15
  pts <- pts + 2 * sum(SUBSETS5 %*% v == 15)

  # Pairs: 2 points for every pair of equal rank
  cnt <- tabulate(r, nbins = 13)
  pts <- pts + 2 * sum(choose(cnt, 2))

  # Runs: longest run only; multiplying by rank counts handles
  # double, triple and double-double runs
  for (len in 5:3) {
    run_pts <- 0
    for (s in 1:(14 - len)) {
      idx <- s:(s + len - 1)
      if (all(cnt[idx] > 0)) run_pts <- run_pts + len * prod(cnt[idx])
    }
    if (run_pts > 0) {
      pts <- pts + run_pts
      break
    }
  }

  # Flush: 4 in hand (hand only) or 5 including the starter
  hs <- card_suit(hand)
  ss <- card_suit(starter)
  if (all(hs == hs[1])) {
    if (hs[1] == ss) {
      pts <- pts + 5
    } else if (!is_crib) {
      pts <- pts + 4
    }
  }

  # Nobs: jack in hand matching the starter's suit
  if (any(card_rank(hand) == 11 & card_suit(hand) == ss)) pts <- pts + 1

  pts
}


# -----------------------------------------------------------------------------
# choose_discard(): pick the 4 of 6 cards with the highest expected hand score,
# averaged over the possible starter cards. The crib is ignored.
#   starter_sample : average over a random sample of this many starters
#                    instead of every unseen card (faster, a bit noisier)
#   pool           : the cards that exist in the deck (changes when ranks
#                    are removed with exclude_ranks)
# -----------------------------------------------------------------------------
choose_discard <- function(hand6, starter_sample = Inf, pool = 1:52) {
  unseen <- setdiff(pool, hand6)
  if (is.finite(starter_sample) && starter_sample < length(unseen)) {
    unseen <- sample(unseen, starter_sample)
  }

  keep_idx <- combn(6, 4)  # the 15 ways to keep 4 of 6
  ev <- apply(keep_idx, 2, function(k) {
    keep <- hand6[k]
    mean(vapply(unseen, function(s) score_hand(keep, s), numeric(1)))
  })

  best <- which.max(ev)
  list(keep    = hand6[keep_idx[, best]],
       discard = hand6[-keep_idx[, best]])
}


# -----------------------------------------------------------------------------
# sim_hand(): deal and score one hand.
#   you_deal      : TRUE = the crib is yours
#   heels         : dealer scores 2 if the starter is a jack
#   exclude_ranks : ranks to remove from the deck, e.g. 5 for "no 5s"
# -----------------------------------------------------------------------------
sim_hand <- function(you_deal, starter_sample = Inf, heels = TRUE,
                     exclude_ranks = integer(0)) {
  pool <- setdiff(1:52, which(card_rank(1:52) %in% exclude_ranks))
  deck <- sample(pool)
  you_cards <- deck[1:6]
  opp_cards <- deck[7:12]
  starter   <- deck[13]

  you <- choose_discard(you_cards, starter_sample, pool)
  opp <- choose_discard(opp_cards, starter_sample, pool)
  crib <- c(you$discard, opp$discard)

  you_hand  <- score_hand(you$keep, starter)
  opp_hand  <- score_hand(opp$keep, starter)
  crib_pts  <- score_hand(crib, starter, is_crib = TRUE)
  heels_pts <- if (heels && card_rank(starter) == 11) 2 else 0

  data.frame(
    you_deal   = you_deal,
    you_hand   = you_hand,
    opp_hand   = opp_hand,
    crib       = crib_pts,
    heels      = heels_pts,
    you_total  = you_hand + if (you_deal)  crib_pts + heels_pts else 0,
    opp_total  = opp_hand + if (!you_deal) crib_pts + heels_pts else 0,
    you_keep   = rank_str(you$keep),
    opp_keep   = rank_str(opp$keep),
    crib_cards = rank_str(crib),
    stringsAsFactors = FALSE
  )
}


# -----------------------------------------------------------------------------
# simulate_crib(): n deals with you as dealer, n deals with you as non-dealer.
# Returns
#   $results : one row per deal
#   $summary : average points per deal, your crib vs. opponent's crib
#   $ranks   : rank_stats() of the results
# -----------------------------------------------------------------------------
simulate_crib <- function(n = 1000, starter_sample = Inf, heels = TRUE,
                          exclude_ranks = integer(0)) {
  res <- do.call(rbind, c(
    lapply(seq_len(n), function(i) sim_hand(TRUE,  starter_sample, heels, exclude_ranks)),
    lapply(seq_len(n), function(i) sim_hand(FALSE, starter_sample, heels, exclude_ranks))
  ))

  summary <- aggregate(cbind(you_total, opp_total) ~ you_deal, data = res, FUN = mean)
  summary$you_deal <- ifelse(summary$you_deal, "your crib", "opponent's crib")
  summary$diff <- summary$you_total - summary$opp_total
  names(summary)[1] <- "situation"

  list(results = res, summary = summary, ranks = rank_stats(res))
}


# -----------------------------------------------------------------------------
# rank_stats(): for each rank, the average score of every hand (or crib) that
# contained at least one card of that rank.
#   hand_all_avg : kept hands, yours and opponent's pooled
#   crib_all_avg : cribs
#
# A rank gets credit for the whole hand it travels with, not just the points
# it made itself. The starter is not counted as part of the hand here.
# -----------------------------------------------------------------------------
rank_stats <- function(results) {
  parse <- function(s) lapply(strsplit(s, "-", fixed = TRUE), as.integer)
  you_k <- parse(results$you_keep)
  opp_k <- parse(results$opp_keep)
  crib  <- parse(results$crib_cards)

  rows <- lapply(1:13, function(r) {
    in_you  <- vapply(you_k, function(x) r %in% x, logical(1))
    in_opp  <- vapply(opp_k, function(x) r %in% x, logical(1))
    in_crib <- vapply(crib,  function(x) r %in% x, logical(1))

    # skip ranks that never appeared (e.g. removed with exclude_ranks)
    if (!any(in_you) && !any(in_opp) && !any(in_crib)) return(NULL)

    data.frame(
      rank         = RANK_LABELS[r],
      hand_all_avg = mean(c(results$you_hand[in_you], results$opp_hand[in_opp])),
      crib_all_avg = mean(results$crib[in_crib]),
      stringsAsFactors = FALSE
    )
  })

  do.call(rbind, rows)
}
