# 02_network.R
# Builds the skill co-occurrence network and computes the basic metrics.
#
# Nodes = skills. Two skills are linked if they appear in the same posting.
# Edge weight = number of postings that list both skills.
#
# Input:  data/clean/posting_skills.csv
# Output: results/network_summary.csv  size, density, avg degree, ...
#         results/node_metrics.csv     degree, strength, betweenness per skill
#         results/full_graph.rds, results/backbone.rds  (igraph objects)
#
# Run from the repository root:  Rscript R/02_network.R

library(data.table)
library(Matrix)
suppressPackageStartupMessages(library(igraph))

# The disparity filter, shared by this script and 03_analysis.R
source("R/disparity_filter.R")

skills <- fread("data/clean/posting_skills.csv")

# ---- 1. Bipartite network -> skill-skill projection ----
# B is a posting x skill matrix with a 1 where the posting lists the skill.
# t(B) %*% B gives, for every pair of skills, how many postings list both.
build_skill_graph <- function(pairs) {
  post_f  <- factor(pairs$id)
  skill_f <- factor(pairs$skill)
  B <- sparseMatrix(i = as.integer(post_f), j = as.integer(skill_f), x = 1,
                    dimnames = list(levels(post_f), levels(skill_f)))
  co <- t(B) %*% B
  freq <- diag(co)          # diagonal = number of postings per skill
  diag(co) <- 0             # no self loops
  g <- graph_from_adjacency_matrix(co, mode = "undirected", weighted = TRUE)
  V(g)$postings <- freq[V(g)$name]
  g
}

g_full <- build_skill_graph(skills)

# ---- 2. Backbone ----
# The full projection is very dense because every posting becomes a clique
# of all its skills. The disparity filter (Serrano et al. 2009) keeps only
# edges whose weight is unusually large for at least one of the two skills.
alpha <- 0.05
g_back <- disparity_backbone(g_full, alpha)

# ---- 3. Whole-network summary ----
summarise_graph <- function(g, name) {
  data.table(
    network     = name,
    nodes       = vcount(g),
    edges       = ecount(g),
    density     = edge_density(g),
    avg_degree  = mean(degree(g)),
    avg_strength = mean(strength(g)),
    components  = components(g)$no,
    clustering  = transitivity(g, type = "global"),
    avg_path    = mean_distance(g, weights = NA)   # number of hops, ignore weights
  )
}

summary_tab <- rbind(summarise_graph(g_full, "full projection"),
                     summarise_graph(g_back, paste0("backbone (alpha=", alpha, ")")))
print(summary_tab)

# ---- 4. Node metrics on the backbone ----
# For betweenness, igraph treats weights as distances, so a strong link
# should be a SHORT distance. We use 1 / weight for that.
dist_w <- 1 / E(g_back)$weight

nodes <- data.table(
  skill       = V(g_back)$name,
  postings    = V(g_back)$postings,
  degree      = degree(g_back),
  strength    = strength(g_back),
  betweenness = betweenness(g_back, weights = dist_w, normalized = TRUE),
  eigenvector = eigen_centrality(g_back)$vector
)
nodes <- nodes[order(-strength)]

cat("\nTop 15 skills by strength:\n")
print(head(nodes, 15))

cat("\nTop 15 skills by betweenness:\n")
print(head(nodes[order(-betweenness)], 15))

# ---- 5. Save ----
dir.create("results", showWarnings = FALSE)
fwrite(summary_tab, "results/network_summary.csv")
fwrite(nodes, "results/node_metrics.csv")
saveRDS(g_full, "results/full_graph.rds")
saveRDS(g_back, "results/backbone.rds")
cat("\nSaved results/network_summary.csv, results/node_metrics.csv and graphs\n")
