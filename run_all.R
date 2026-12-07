# run_all.R
# Runs the whole project from raw data to figures.
# Open R in the repository folder and run:  source("run_all.R")
# or from a terminal:                       Rscript run_all.R
#
# Packages needed: data.table, Matrix, igraph, ggplot2
#   install.packages(c("data.table", "Matrix", "igraph", "ggplot2"))

source("R/01_clean.R")      # raw postings -> clean posting/skill tables
source("R/02_network.R")    # co-occurrence network, backbone, centrality
source("R/03_analysis.R")   # research questions 1-4 + robustness check
source("R/04_figures.R")    # figures for the report
