# 04_figures.R
# Makes the figures used in the report and slides.
#
# Input:  results/ (from 02_network.R and 03_analysis.R)
# Output: figures/*.png
#
# Run from the repository root:  Rscript R/04_figures.R

library(data.table)
library(ggplot2)
suppressPackageStartupMessages(library(igraph))

set.seed(421)   # the network layout is random, this keeps it the same
dir.create("figures", showWarnings = FALSE)

g     <- readRDS("results/backbone.rds")
comm  <- fread("results/communities.csv")
nodes <- fread("results/node_metrics.csv")

# ---- Community names ----
# Louvain numbers communities arbitrarily, so we name each one by a skill
# we know is inside it (we picked the names after reading the member lists).
name_by_member <- c("javascript" = "Web & .NET",
                    "python"     = "Backend, cloud & data",
                    "linux"      = "Systems & embedded",
                    "git"        = "Dev tools, Java & mobile",
                    "patent law" = "Patent / IP engineering")
comm[, label := "Other"]
for (s in names(name_by_member)) {
  k <- comm[skill == s, community]
  comm[community == k, label := name_by_member[[s]]]
}
fwrite(comm, "results/communities.csv")   # save with the names

# One fixed colour per community (checked for colour-blind safety)
comm_colours <- c("Web & .NET" = "#257de0",
                  "Backend, cloud & data" = "#f47230",
                  "Systems & embedded" = "#00b894",
                  "Dev tools, Java & mobile" = "#f2a600",
                  "Patent / IP engineering" = "#ee7fac")

nodes <- merge(nodes, comm[, .(skill, label)], by = "skill")

theme_set(theme_minimal(base_size = 11) +
          theme(panel.grid.minor = element_blank(),
                legend.position = "bottom"))

# =====================================================================
# Figure 1: the backbone network (100 strongest skills)
# =====================================================================
top <- head(nodes[order(-strength), skill], 100)
sub <- induced_subgraph(g, top)
lab <- comm$label[match(V(sub)$name, comm$skill)]
st  <- strength(g)[V(sub)$name]

lay <- layout_with_fr(sub, weights = log1p(E(sub)$weight))
png("figures/fig1_backbone.png", width = 2400, height = 2000, res = 300)
par(mar = c(0, 0, 0, 0))
plot(sub, layout = lay,
     vertex.size = 2 + 10 * sqrt(st / max(st)),
     vertex.color = comm_colours[lab],
     vertex.frame.color = "white",
     vertex.label = ifelse(rank(-st) <= 30, V(sub)$name, NA),   # label top 30
     vertex.label.cex = 0.6, vertex.label.color = "#222222",
     vertex.label.family = "sans",
     edge.width = 0.3 + 2 * E(sub)$weight / max(E(sub)$weight),
     edge.color = adjustcolor("grey60", alpha.f = 0.35))
legend("bottomleft", legend = names(comm_colours), pt.bg = comm_colours,
       pch = 21, col = "white", pt.cex = 1.5, cex = 0.6, bty = "n")
dev.off()

# =====================================================================
# Figure 2: popularity vs betweenness (RQ1 / RQ3)
# =====================================================================
nodes[, show := rank(-betweenness) <= 12 | skill %in% c("sql", "git", "docker", "kubernetes")]
p2 <- ggplot(nodes, aes(postings, betweenness, colour = label)) +
  geom_point(size = 2, alpha = 0.8) +
  geom_text(data = nodes[show == TRUE], aes(label = skill), colour = "#222222",
            size = 3, vjust = -0.8, check_overlap = TRUE) +
  scale_x_log10() +
  scale_y_sqrt() +
  scale_colour_manual(values = comm_colours, name = NULL) +
  labs(x = "Number of postings listing the skill (log scale)",
       y = "Betweenness centrality (square-root scale)") +
  guides(colour = guide_legend(nrow = 2))
ggsave("figures/fig2_popularity_vs_betweenness.png", p2, width = 7, height = 5, dpi = 300)

# =====================================================================
# Figure 3: degree distribution, full projection vs backbone
# =====================================================================
g_full <- readRDS("results/full_graph.rds")
ccdf <- function(k, name) {
  k <- sort(unique(k))
  data.table(degree = k, share = sapply(k, function(x) mean(degs[[name]] >= x)), network = name)
}
degs <- list("Full projection" = degree(g_full), "Backbone" = degree(g))
dd <- rbind(ccdf(degs[[1]], "Full projection"), ccdf(degs[[2]], "Backbone"))
p3 <- ggplot(dd, aes(degree, share, colour = network)) +
  geom_line(linewidth = 0.8) +
  scale_x_log10() + scale_y_log10() +
  scale_colour_manual(values = c("Full projection" = "#9c9c9c", "Backbone" = "#257de0"),
                      name = NULL) +
  labs(x = "Degree k (log scale)", y = "Share of skills with degree >= k (log scale)")
ggsave("figures/fig3_degree_distribution.png", p3, width = 6, height = 4, dpi = 300)

# =====================================================================
# Figure 4: where each role's postings fall (RQ2)
# =====================================================================
rt <- fread("results/rq2_role_by_community.csv")
setnames(rt, c("role", "community", "pct"))
rt[, community := comm$label[match(community, comm$community)]]
p4 <- ggplot(rt, aes(community, role, fill = pct)) +
  geom_tile(colour = "white", linewidth = 1) +
  geom_text(aes(label = pct, colour = pct > 50), size = 3.2) +
  scale_colour_manual(values = c("TRUE" = "white", "FALSE" = "#222222"), guide = "none") +
  scale_fill_gradient(low = "#eef5fd", high = "#0f4a96", name = "% of role's postings") +
  labs(x = NULL, y = NULL) +
  theme(axis.text.x = element_text(angle = 25, hjust = 1), panel.grid = element_blank())
ggsave("figures/fig4_role_by_community.png", p4, width = 7, height = 4.2, dpi = 300)

# =====================================================================
# Figure 5: biggest entry vs senior gaps (RQ4)
# =====================================================================
sh <- fread("results/rq4_skill_shares.csv")
gaps <- rbind(head(sh[order(-diff)], 10), head(sh[order(diff)], 10))
gaps[, more_in := ifelse(diff > 0, "More in senior postings", "More in entry postings")]
gaps[, skill_lab := paste0(skill, ifelse(p_adj < 0.05, " *", ""))]   # * = significant
gaps[, skill_lab := factor(skill_lab, levels = skill_lab[order(diff)])]
p5 <- ggplot(gaps, aes(diff, skill_lab, fill = more_in)) +
  geom_col(width = 0.7) +
  geom_vline(xintercept = 0, colour = "#666666") +
  scale_fill_manual(values = c("More in senior postings" = "#257de0",
                               "More in entry postings" = "#f47230"), name = NULL) +
  labs(x = "Senior % minus entry % of postings listing the skill",
       y = NULL, caption = "* significant after Benjamini-Hochberg correction (p < 0.05)")
ggsave("figures/fig5_entry_vs_senior.png", p5, width = 6.5, height = 5, dpi = 300)

cat("Saved 5 figures in figures/\n")
