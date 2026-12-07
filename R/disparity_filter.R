# disparity_filter.R
# Disparity filter backbone (Serrano, Boguna & Vespignani, PNAS 2009).
#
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

  backbone <- subgraph_from_edges(g, which(keep), delete.vertices = TRUE)
  backbone
}
