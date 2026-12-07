# Mapping the Skill Network of Software-Related Jobs

COSC 421 (Network Science) final project.
Kinjal Chandel (54967674), Chirayu Ahuja (72904923), Krish Khullar (40063901)

We build a network where **nodes are skills** and **edges link skills that appear
in the same job posting** (weight = number of postings that list both), using
9,380 LinkedIn software engineering postings. We use it to find central skills,
skill communities, bridge skills, and differences between entry-level and senior
postings.

## Data

`data/raw/postings.csv` is the Kaggle "LinkedIn Software Engineering Jobs Dataset"
by asaniczka: https://www.kaggle.com/datasets/asaniczka/software-engineer-job-postings-linkedin
(9,380 postings, US/UK/Canada/Australia, first seen Dec 2023 to Jan 2024).

## How to reproduce

You need R (we used 4.4) and these packages:

```r
install.packages(c("data.table", "Matrix", "igraph", "ggplot2"))
```

Then, from this folder:

```
Rscript run_all.R
```

It takes about a minute and rebuilds everything in `data/clean/`, `results/` and
`figures/`. Random steps (Louvain, sampling, layout) use `set.seed(421)`, so the
numbers are the same on every run.

## Files

| File | What it does |
|---|---|
| `R/01_clean.R` | Removes empty/duplicate postings, merges skill spellings, drops soft skills, keeps skills in at least 30 postings, labels level and role |
| `R/functions.R` | `build_skill_graph()` (bipartite projection) and `disparity_backbone()` (Serrano et al. 2009) |
| `R/02_network.R` | Builds the full network and the alpha = 0.05 backbone, computes degree, strength, betweenness and eigenvector centrality |
| `R/03_analysis.R` | RQ1 to RQ4 and the robustness checks (alpha = 0.01/0.05/0.10, Louvain stability) |
| `R/04_figures.R` | Figures in `figures/` |
| `results/` | All output tables (CSV) and the saved graphs (RDS) |
| `WORKLOG.md` | What we did at each step and the problems we ran into |
| `report/final_report.docx` | Final report (Springer LNCS format, Word) |

## Research questions

1. Which skills are the most central, and does centrality tell us more than popularity?
2. Do skill communities correspond to software job types (frontend, backend, data, DevOps, ...)?
3. Which skills act as bridges between communities?
4. How does the skill network differ between entry-level and senior postings?
