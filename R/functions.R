# functions.R
# Two functions used by both 02_network.R and 03_analysis.R.

library(Matrix)
suppressPackageStartupMessages(library(igraph))

# ---- Build the skill co-occurrence network ----
# pairs: a table with columns id (posting) and skill.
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

# ---- Disparity filter backbone (Serrano, Boguna & Vespignani, PNAS 2009) ----
# For an edge between skills i and j with weight w:
#   p     = w / strength(i)              share of i's links that go to j
#   alpha = (1 - p)^(degree(i) - 1)      chance of a share this big at random
# The edge is kept if alpha < cutoff for i OR for j, meaning at least one
# of the two skills links to the other far more than chance would give.
disparity_backbone <- function(g, cutoff = 0.05) {
  ends <- ends(g, E(g), names = FALSE)
  w <- E(g)$weight
  s <- strength(g)
  k <- degree(g)

  alpha_from <- function(node) {
    p <- w / s[node]
    a <- (1 - p)^(k[node] - 1)
    a[k[node] == 1] <- 0   # a node with one link always keeps it
    a
  }
  keep <- alpha_from(ends[, 1]) < cutoff | alpha_from(ends[, 2]) < cutoff

  subgraph_from_edges(g, which(keep), delete.vertices = TRUE)
}
