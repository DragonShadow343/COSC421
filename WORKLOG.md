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

## Step 3: Answering the research questions (`R/03_analysis.R`)

We moved the graph-building code and the disparity filter into `R/functions.R`,
because this script needs them too (for the entry/senior networks and the alpha
check).

**RQ1, central skills.** Degree, strength and eigenvector centrality are all
strongly correlated with how many postings list a skill (Spearman 0.87, 0.90 and
0.84). So by themselves they mostly measure popularity. Betweenness is much less
tied to popularity (0.46). C++ is 6th by postings but 3rd by betweenness, while
SQL is 5th by postings but only 0.02 betweenness. Some small skills also rank
high on betweenness, like "databases" (58th by postings, 8th by betweenness) and
DNS.

**RQ2, communities.** Louvain on the backbone found 5 communities, modularity
0.199. We named them after reading their member lists: Web & .NET, Backend/cloud/
data, Systems & embedded, Dev tools/Java/mobile, and a small Patent/IP
engineering group. To compare with job roles, we gave each posting the community
most of its skills belong to. NMI against the role labels is 0.15 over all
postings and 0.38 if we only use postings with a specific role in the title.
Backend (91%), embedded (91%), DevOps/cloud (83%) and frontend (80%) postings
mostly fall in "their" community. Full-stack is split between backend (64%) and
web (33%), as you would expect.

**RQ3, bridges.** Python, Java, C++, JavaScript, AWS and C# have the highest
betweenness, and each connects to all 5 communities (participation coefficient
around 0.63 to 0.70).

**RQ4, entry vs senior.** We capped each company at 10 postings per level
(920 entry, 5,365 senior left) and compared the entry network against 100 random
senior samples of the same size. The structure is almost the same (density 0.168
vs 0.176). The strength ranking of skills differs more between entry and senior
(Spearman 0.75) than between two senior samples (0.85), so the difference is real
and not just sampling noise. Senior postings ask significantly more for AWS,
TypeScript, React, Node.js, Terraform and Redis. Entry postings ask more for C++
and operating systems.

**Robustness.** With alpha = 0.01 and 0.10 the backbone has 3,794 and 10,010
edges, but modularity stays around 0.20, there are 5 or 6 communities, and 9 of
the top 10 betweenness skills are the same. Louvain gives slightly different
communities each run, so we ran it 20 more times: mean NMI with our main partition
is 0.80.

Problems we hit:

- **One recruiter made its own community.** IP Recruiter Group posted 93 entry
  postings with nearly the same patent-law skill list. These skills form the
  whole "Patent/IP" community and show up as "entry skills". Capping at 10
  postings per company shrank this but did not remove it completely, since the
  patent skills are still significant, but only at about 1% of entry postings.
- **A Canonical (Ubuntu) block.** Many Canonical postings list LXD, Juju, MAAS
  and similar tools, which pulls them into the Systems community. This is the
  same single-employer problem on a smaller scale.
- **Generic job titles.** 73% of postings have a generic title, which is why NMI
  over all postings is low. We report NMI on specific-role postings as well.
- **Size difference between levels.** A bigger group of postings makes a denser
  network just by itself, so we compared entry against size-matched senior
  samples.
- `prop.test` warned about small counts for rare skills. We kept the test (those
  skills are not significant anyway) and corrected the p-values for multiple
  testing with Benjamini-Hochberg.

## Step 4: Figures (`R/04_figures.R`) and `run_all.R`

Five figures: the backbone network coloured by community, popularity vs
betweenness, the degree distribution, roles vs communities, and the entry vs
senior gaps. `run_all.R` runs all four scripts in order. We ran it twice and got
the same numbers both times.
