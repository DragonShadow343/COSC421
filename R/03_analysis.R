# 03_analysis.R
# Answers the four research questions and runs a robustness check.
#
# RQ1  Which skills are most central, and is centrality more than popularity?
# RQ2  Do skill communities match software job types?
# RQ3  Which skills are bridges between communities?
# RQ4  How do entry-level and senior skill networks differ?
# Extra: do the answers change with a different backbone alpha?
#
# Input:  data/clean/*.csv, results/backbone.rds (from 02_network.R)
# Output: results/rq*.csv, results/sensitivity.csv, results/communities.csv
#
# Run from the repository root:  Rscript R/03_analysis.R

library(data.table)
source("R/functions.R")

set.seed(421)   # Louvain and the random samples use random numbers

posts  <- fread("data/clean/postings_clean.csv")
skills <- fread("data/clean/posting_skills.csv")
g      <- readRDS("results/backbone.rds")
nodes  <- fread("results/node_metrics.csv")

# =====================================================================
# RQ1. Centrality vs popularity
# =====================================================================
# If a centrality measure just copies how many postings list the skill,
# it tells us nothing new. Spearman correlation with posting count shows
# how much each measure adds beyond popularity.
measures <- c("degree", "strength", "betweenness", "eigenvector")
rq1_cor <- data.table(
  measure  = measures,
  spearman_with_postings = sapply(measures, function(m)
    cor(nodes$postings, nodes[[m]], method = "spearman"))
)
cat("RQ1: Spearman correlation of each centrality with posting count\n")
print(rq1_cor)

# Top 10 skills under each measure, side by side
rq1_top <- data.table(rank = 1:10)
for (m in c("postings", measures)) {
  rq1_top[[m]] <- head(nodes[order(-nodes[[m]]), skill], 10)
}
cat("\nRQ1: Top 10 skills by each measure\n")
print(rq1_top)

# Skills whose betweenness rank is much higher than their popularity rank
nodes[, rank_postings := frank(-postings, ties.method = "min")]
nodes[, rank_betweenness := frank(-betweenness, ties.method = "min")]
cat("\nRQ1: Skills that rank far higher on betweenness than on popularity\n")
print(head(nodes[rank_betweenness <= 30][order(rank_betweenness - rank_postings),
                 .(skill, postings, rank_postings, rank_betweenness)], 8))

# =====================================================================
# RQ2. Communities (Louvain) and job roles
# =====================================================================
louvain <- cluster_louvain(g, weights = E(g)$weight)
V(g)$community <- membership(louvain)
cat("\nRQ2: Louvain found", length(louvain), "communities, modularity =",
    round(modularity(louvain), 3), "\n")

# Describe each community by its 8 strongest skills
comm <- data.table(skill = V(g)$name, community = V(g)$community,
                   strength = strength(g))
comm_summary <- comm[order(-strength), .(size = .N,
                     top_skills = paste(head(skill, 8), collapse = ", ")),
                     by = community][order(-size)]
print(comm_summary)

# To compare with roles, each posting gets the community that most of its
# skills belong to. Then NMI tells us how well communities match roles
# (0 = no match, 1 = perfect match).
posting_comm <- merge(skills, comm[, .(skill, community)], by = "skill")
posting_comm <- posting_comm[, .N, by = .(id, community)][order(id, -N)]
posting_comm <- posting_comm[, .SD[1], by = id]          # majority community
posting_comm <- merge(posting_comm, posts[, .(id, role)], by = "id")

nmi_all <- compare(posting_comm$community, as.integer(factor(posting_comm$role)),
                   method = "nmi")
specific <- posting_comm[role != "general"]
nmi_specific <- compare(specific$community, as.integer(factor(specific$role)),
                        method = "nmi")
cat("NMI, all postings:", round(nmi_all, 3),
    "| NMI, postings with a specific role only:", round(nmi_specific, 3), "\n")

# Cross table: which community do postings of each role fall into (row %)
role_tab <- round(100 * prop.table(table(specific$role, specific$community), 1))
cat("\nRQ2: % of each role's postings in each community\n")
print(role_tab)

# =====================================================================
# RQ3. Bridge skills
# =====================================================================
# A bridge skill has high betweenness AND links to many communities.
# Participation coefficient P = 1 - sum over communities of (share of the
# skill's strength going to that community)^2. P near 0 = all links inside
# one community, higher P = links spread over many communities.
el <- as_data_frame(g, what = "edges")
el <- rbind(data.table(skill = el$from, other = el$to,   w = el$weight),
            data.table(skill = el$to,   other = el$from, w = el$weight))
el[, other_comm := V(g)$community[match(other, V(g)$name)]]
bridge <- el[, .(w = sum(w)), by = .(skill, other_comm)]
bridge <- bridge[, .(communities_reached = .N,
                     participation = 1 - sum((w / sum(w))^2)), by = skill]
bridge <- merge(nodes[, .(skill, postings, betweenness)], bridge, by = "skill")
bridge <- merge(bridge, comm[, .(skill, community)], by = "skill")
bridge <- bridge[order(-betweenness)]
cat("\nRQ3: Top 15 skills by betweenness, with communities reached\n")
print(head(bridge, 15))

# =====================================================================
# RQ4. Entry-level vs senior
# =====================================================================
# Problem: a few companies post many near-identical entry ads, which
# could make their skills look like "entry skills". So we cap every
# company at 10 postings per level, chosen at random.
cat("\nRQ4: Companies with the most entry-level postings (before cap)\n")
print(head(posts[level == "entry", .N, by = company][order(-N)], 5))

cap <- 10
capped <- posts[, .SD[sample(.N, min(.N, cap))], by = .(company, level)]
cat("After capping at", cap, "per company: ")
print(table(capped$level))

entry_ids  <- capped[level == "entry", id]
senior_ids <- capped[level == "senior", id]
n_entry    <- length(entry_ids)

# Network-level numbers for one group of postings
level_stats <- function(ids) {
  pairs <- skills[id %in% ids]
  gl <- build_skill_graph(pairs)
  bl <- disparity_backbone(gl, 0.05)
  list(stats = data.table(nodes = vcount(gl), density = edge_density(gl),
                          avg_degree = mean(degree(gl)),
                          clustering = transitivity(gl, "global"),
                          backbone_density = edge_density(bl),
                          backbone_avg_degree = mean(degree(bl))),
       strength = strength(gl))
}

# There are many more senior postings, and a bigger sample makes a denser
# network just by itself. So we compare entry against 100 random senior
# samples of the SAME size.
entry <- level_stats(entry_ids)
senior_runs <- lapply(1:100, function(r) level_stats(sample(senior_ids, n_entry)))
senior_stats <- rbindlist(lapply(senior_runs, `[[`, "stats"))

rq4_net <- rbind(
  cbind(group = "entry", entry$stats),
  cbind(group = "senior (mean of 100)", senior_stats[, lapply(.SD, mean)]),
  cbind(group = "senior (sd of 100)",   senior_stats[, lapply(.SD, sd)])
)
cat("\nRQ4: Network structure, entry vs size-matched senior\n")
print(rq4_net)

# Do the same skills come out on top? Spearman between entry strength and
# each senior sample's strength, over the skills both networks have.
rank_rho <- sapply(senior_runs, function(run) {
  common <- intersect(names(entry$strength), names(run$strength))
  cor(entry$strength[common], run$strength[common], method = "spearman")
})
# Baseline: two senior samples compared with each other. If entry vs senior
# is lower than senior vs senior, the difference is real, not sampling noise.
base_rho <- sapply(1:50, function(r) {
  a <- senior_runs[[r]]$strength; b <- senior_runs[[r + 50]]$strength
  common <- intersect(names(a), names(b))
  cor(a[common], b[common], method = "spearman")
})
cat("Strength-rank Spearman, entry vs senior:", round(mean(rank_rho), 3),
    "| senior vs senior baseline:", round(mean(base_rho), 3), "\n")

# Which skills are asked for more at one level? Share of postings that list
# the skill, compared with a two-proportion test (capped data).
share <- merge(skills, capped[, .(id, level)], by = "id")
share <- share[, .N, by = .(skill, level)]
share <- dcast(share, skill ~ level, value.var = "N", fill = 0)
n_sen <- length(senior_ids)
share[, `:=`(entry_pct  = 100 * entry / n_entry,
             senior_pct = 100 * senior / n_sen)]
share[, diff := senior_pct - entry_pct]
# suppressWarnings: rare skills give small counts, prop.test warns about the
# chi-squared approximation. Those skills don't reach significance anyway.
share[, p_value := mapply(function(a, b)
  suppressWarnings(prop.test(c(a, b), c(n_entry, n_sen))$p.value), entry, senior)]
share[, p_adj := p.adjust(p_value, method = "BH")]   # many tests, so adjust
rq4_gaps <- rbind(head(share[order(-diff)], 10), head(share[order(diff)], 10))
cat("\nRQ4: Biggest gaps in % of postings (positive = more senior)\n")
print(rq4_gaps[, .(skill, entry_pct = round(entry_pct, 1),
                   senior_pct = round(senior_pct, 1), diff = round(diff, 1),
                   p_adj = signif(p_adj, 2))])

# =====================================================================
# Robustness: backbone alpha = 0.01, 0.05, 0.10
# =====================================================================
# Every result above uses the alpha = 0.05 backbone, so we check that
# the main findings hold for a stricter and a looser cutoff.
g_full <- readRDS("results/full_graph.rds")
top10_main <- head(bridge$skill, 10)
sens <- rbindlist(lapply(c(0.01, 0.05, 0.10), function(a) {
  b <- disparity_backbone(g_full, a)
  btw <- betweenness(b, weights = 1 / E(b)$weight, normalized = TRUE)
  lv <- cluster_louvain(b, weights = E(b)$weight)
  data.table(alpha = a, nodes = vcount(b), edges = ecount(b),
             density = edge_density(b), avg_degree = mean(degree(b)),
             communities = length(lv), modularity = modularity(lv),
             top10_betweenness_overlap = length(intersect(names(sort(-btw))[1:10],
                                                          top10_main)))
}))
cat("\nRobustness check over alpha\n")
print(sens)

# Louvain is random, so different seeds can give slightly different
# communities. Run it 20 more times and compare to our main partition.
seed_nmi <- sapply(1:20, function(r) {
  lv <- cluster_louvain(g, weights = E(g)$weight)
  compare(membership(lv), V(g)$community, method = "nmi")
})
cat("Louvain over 20 runs: mean NMI with main partition =", round(mean(seed_nmi), 3),
    "(min", round(min(seed_nmi), 3), ")\n")

# =====================================================================
# Save everything
# =====================================================================
fwrite(rq1_cor, "results/rq1_correlations.csv")
fwrite(rq1_top, "results/rq1_top10.csv")
fwrite(comm, "results/communities.csv")
fwrite(comm_summary, "results/rq2_communities.csv")
fwrite(data.table(nmi_all, nmi_specific, modularity = modularity(louvain)),
       "results/rq2_nmi.csv")
fwrite(as.data.table(role_tab), "results/rq2_role_by_community.csv")
fwrite(bridge, "results/rq3_bridges.csv")
fwrite(rq4_net, "results/rq4_network_stats.csv")
fwrite(data.table(entry_vs_senior = mean(rank_rho), senior_vs_senior = mean(base_rho)),
       "results/rq4_rank_correlation.csv")
fwrite(share[order(-diff)], "results/rq4_skill_shares.csv")
fwrite(sens, "results/sensitivity.csv")
fwrite(data.table(mean_nmi = mean(seed_nmi), min_nmi = min(seed_nmi)),
       "results/louvain_stability.csv")
cat("\nSaved results/rq*.csv and results/sensitivity.csv\n")
