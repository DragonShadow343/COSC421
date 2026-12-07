# Work Log

Notes on what we did, in order, and why.

## Step 1: Data cleaning (`R/01_clean.R`)

We started with the Kaggle "LinkedIn Software Engineering Jobs Dataset"
(asaniczka), which has 9,380 software engineering postings scraped from LinkedIn
in the US, UK, Canada and Australia. Each posting has a `job_skills` column with
a comma-separated list of skills.

What we did:

- **Removed bad rows.** 13 postings had no skills, and some jobs were posted
  more than once (same title, company and location). That left 8,839 postings.
- **Split the skill lists.** Every posting became several (posting, skill) rows.
  There were 31,396 distinct raw skill strings, way too many, because the same
  skill is written in lots of ways ("Golang" / "Go", "Postgres" / "PostgreSQL",
  "RESTful APIs" / "REST APIs" / "REST").
- **Merged spelling variants.** We lower-cased everything and built a synonym
  table by looking at the most common strings and merging the obvious
  duplicates. "HTML/CSS" and "C/C++" were split into two skills each.
- **Removed soft and generic skills.** Things like communication, teamwork,
  agile, problem solving and "software engineering" show up in almost every
  posting. They would connect to every other skill and hide the real structure,
  so we dropped them.
- **Kept skills in at least 30 postings.** Most raw strings appear only once or
  twice. With a cutoff of 30 we kept 519 skills. Postings left with fewer than 2
  skills were dropped, since they can't create an edge. That left **8,583
  postings**.
- **Labelled each posting:**
  - Level: LinkedIn "Associate" = entry (1,176), "Mid senior" = senior (7,407).
  - Role from keywords in the job title: backend, frontend, full-stack,
    DevOps/cloud, data/ML, embedded, mobile, or general. 6,242 titles (73%)
    are just "Software Engineer" or similar, so they get "general".

Problems we noticed:

- The synonym table is never perfect. We fixed the variants we could see among
  the common skills, but rare variants are still separate.
- Entry-level postings are only about 14% of the data, so any entry vs senior
  comparison has to account for the size difference.

## Step 2: Building the network (`R/02_network.R`, `R/disparity_filter.R`)

- **Bipartite network first.** Postings on one side, skills on the other, with
  an edge when a posting lists a skill. We projected it onto the skills: two
  skills are linked if they appear in the same posting, and the edge weight is
  how many postings list both. The network is undirected (co-occurrence has no
  direction) and weighted (some pairs appear together far more often).
- **The full projection was too dense.** 519 skills and 54,438 edges, density
  0.40, average degree 210. Every posting turns into a clique of all its skills,
  so almost everything is linked to everything, and degree mostly just measures
  how common a skill is.
- **Disparity filter backbone (alpha = 0.05).** For each edge we checked whether
  its weight is unusually large compared to that skill's other edges, and kept
  it if so for at least one of the two skills. This left 7,337 edges, density
  0.055, average degree 28.3, still one connected component. Only one skill was
  dropped because it had no significant edges (518 nodes). Clustering went from
  0.60 to 0.22 and the average path is 2.1 hops, so it is still a small world.
- **Node metrics on the backbone:** degree, strength (sum of edge weights),
  betweenness and eigenvector centrality. For betweenness we used 1 / weight as
  the distance, so that skills that appear together a lot count as "close".
- **First look:** Python, Java, AWS, JavaScript and SQL have the highest
  strength. Python, Java, C++, JavaScript and AWS have the highest betweenness.
  SQL is 5th by strength but has low betweenness (0.02), so it is common but not
  a bridge.

Problem we hit: the first run gave an average path length of 40, because igraph
used the edge weights as distances. We switched to plain hop counts for that one
measure.
