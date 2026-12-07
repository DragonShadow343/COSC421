# 01_clean.R
# Cleans the LinkedIn software engineering postings and turns the
# job_skills column into a long table of (posting, skill) pairs.
#
# Input:  data/raw/postings.csv  (Kaggle, asaniczka, 9,380 postings)
# Output: data/clean/postings_clean.csv  one row per posting
#         data/clean/posting_skills.csv  one row per posting-skill pair
#
# Run from the repository root:  Rscript R/01_clean.R

library(data.table)

raw <- fread("data/raw/postings.csv")
setnames(raw, "job level", "job_level")   # column name has a space in it
cat("Raw postings:", nrow(raw), "\n")

# ---- 1. Drop postings with no skills and duplicate postings ----
# Same title + company + location is treated as the same job posted twice.
posts <- raw[!is.na(job_skills) & job_skills != ""]
posts <- unique(posts, by = c("job_title", "company", "job_location"))
posts[, id := .I]
cat("After removing empty and duplicate postings:", nrow(posts), "\n")

# ---- 2. Split the skills into one row per (posting, skill) ----
skills <- posts[, .(raw_skill = trimws(unlist(strsplit(job_skills, ",")))), by = id]
skills <- skills[raw_skill != ""]
cat("Distinct raw skill strings:", uniqueN(skills$raw_skill), "\n")

# Lower-case so "Python" and "python" count as the same skill
skills[, skill := tolower(raw_skill)]

# A few strings hold two skills at once, split them
skills[skill == "html/css", skill := "html,css"]
skills[skill == "c/c++",    skill := "c,c++"]
skills <- skills[, .(skill = unlist(strsplit(skill, ","))), by = .(id, raw_skill)]

# ---- 3. Merge spelling variants of the same skill ----
# Left side = variant found in the data, right side = name we keep.
synonyms <- c(
  "golang" = "go",
  "postgres" = "postgresql",
  "nodejs" = "node.js", "node" = "node.js",
  "microsoft azure" = "azure",
  "google cloud" = "gcp", "google cloud platform" = "gcp",
  "amazon web services" = "aws", "amazon web services (aws)" = "aws",
  "react.js" = "react", "reactjs" = "react", "react js" = "react",
  "angularjs" = "angular", "angular.js" = "angular",
  "vue.js" = "vue", "vuejs" = "vue",
  "html5" = "html", "css3" = "css",
  "restful apis" = "rest api", "rest apis" = "rest api", "rest" = "rest api",
  "restful api" = "rest api", "restful" = "rest api", "restful services" = "rest api",
  "objectoriented programming" = "object-oriented programming",
  "oop" = "object-oriented programming",
  "continuous integration" = "ci/cd", "continuous delivery" = "ci/cd",
  "continuous deployment" = "ci/cd", "cicd" = "ci/cd",
  ".net core" = ".net", "asp.net core" = "asp.net",
  "k8s" = "kubernetes",
  "ml" = "machine learning", "ai" = "artificial intelligence",
  "tdd" = "test-driven development",
  "spring framework" = "spring",
  "ms sql server" = "sql server", "microsoft sql server" = "sql server", "mssql" = "sql server",
  "unix/linux" = "linux",
  "cloud" = "cloud computing",
  "testdriven development" = "test-driven development",
  "test driven development" = "test-driven development",
  "testdriven development (tdd)" = "test-driven development",
  "object oriented programming" = "object-oriented programming",
  "objectoriented design" = "object-oriented design",
  "object oriented design" = "object-oriented design",
  "springboot" = "spring boot", "apache spark" = "spark",
  "apache kafka" = "kafka", "nextjs" = "next.js", "node js" = "node.js",
  "mongo" = "mongodb", "aws cloud" = "aws", "aws services" = "aws",
  "aws tools and services" = "aws", "azure cloud" = "azure",
  "nosql databases" = "nosql", "relational database" = "relational databases",
  "rdbms" = "relational databases", "database" = "databases",
  "software development life cycle" = "sdlc",
  "software development lifecycle" = "sdlc",
  "software development life cycle (sdlc)" = "sdlc",
  "ci/cd pipelines" = "ci/cd", "full stack development" = "fullstack development",
  "artificial intelligence (ai)" = "artificial intelligence",
  "ms sql" = "sql server", "api" = "apis", "web apis" = "web api", "webapi" = "web api",
  "restful web services" = "rest api", "http/rest" = "rest api",
  "microservice architecture" = "microservices",
  "microservices architecture" = "microservices",
  "distributed microservices" = "microservices",
  "code reviews" = "code review", "realtime operating systems" = "rtos",
  "cyber security" = "cybersecurity", "opensource frameworks" = "open source frameworks",
  "serviceoriented architecture" = "soa", "service oriented architecture" = "soa",
  "containerization" = "containers", "multithreaded programming" = "multithreading",
  "shell scripting" = "bash", "shell" = "bash", "linux os" = "linux",
  "rails" = "ruby on rails", "ui/ux" = "ui/ux design", "ux design" = "ui/ux design",
  "aws lambda" = "lambda", "c programming" = "c"
)
skills[skill %in% names(synonyms), skill := synonyms[skill]]

# ---- 4. Remove soft skills and generic words ----
# These are not technical skills, and they appear in almost every
# posting, so they would connect to everything and hide the structure.
generic <- c(
  "agile", "agile development", "agile methodologies", "agile methodology",
  "scrum", "kanban", "communication", "communication skills",
  "written communication", "verbal communication", "collaboration",
  "teamwork", "team collaboration", "leadership", "mentoring",
  "problem solving", "problemsolving", "critical thinking",
  "analytical skills", "attention to detail", "time management",
  "interpersonal skills", "customer service", "documentation",
  "project management", "software engineering", "software development",
  "computer science", "computer engineering", "electrical engineering",
  "engineering", "programming", "coding", "software design",
  "bachelor's degree", "bachelors degree", "masters degree", "travel",
  "linkedin", "security clearance", "self-motivated", "organization",
  "innovation", "creativity", "adaptability", "testing", "software",
  "agile practices", "agile software development", "agile/scrum", "agile scrum",
  "problemsolving skills", "crossfunctional collaboration", "crossfunctional teams",
  "remote work", "multitasking", "organizational skills", "prioritization",
  "coaching", "mentorship", "team leadership", "technical leadership",
  "people management", "continuous improvement", "autonomy", "analytical thinking",
  "microsoft office", "microsoft office suite", "ms office", "planning", "research",
  "analysis", "development", "design", "implementation", "services", "frameworks",
  "operations", "maintenance", "best practices", "software engineer", "stem", "pto",
  "programming languages", "product development", "product management"
)
skills <- skills[!skill %in% generic]

# A posting sometimes lists the same skill twice after merging, keep one
skills <- unique(skills[, .(id, skill)])

# ---- 5. Keep skills that appear in at least 30 postings ----
# Most of the raw strings appear once or twice (typos, very specific tools).
# 30 postings is roughly 0.3% of the data, rare enough to keep niche
# tools but common enough to remove noise.
min_postings <- 30
skill_counts <- skills[, .N, by = skill]
keep <- skill_counts[N >= min_postings, skill]
skills <- skills[skill %in% keep]
cat("Skills kept (>=", min_postings, "postings):", length(keep), "\n")

# A posting needs at least 2 skills left to create any edge
n_per_post <- skills[, .N, by = id]
good_ids <- n_per_post[N >= 2, id]
skills <- skills[id %in% good_ids]
posts  <- posts[id %in% good_ids]
cat("Postings with 2+ kept skills:", nrow(posts), "\n")

# ---- 6. Label experience level and role ----
# LinkedIn only has two levels in this data: Associate and Mid senior.
posts[, level := ifelse(job_level == "Associate", "entry", "senior")]

# Role comes from keywords in the job title. Order matters: a
# "Full Stack" title should not be caught by the "front end" rule.
title <- tolower(posts$job_title)
posts[, role := "general"]
posts[grepl("embedded|firmware", title), role := "embedded"]
posts[grepl("ios|android|mobile", title), role := "mobile"]
posts[grepl("front ?end|frontend|ui developer|ui engineer", title), role := "frontend"]
posts[grepl("back ?end|backend", title), role := "backend"]
posts[grepl("full ?stack|fullstack", title), role := "fullstack"]
posts[grepl("devops|cloud|site reliability|sre|platform|infrastructure", title), role := "devops_cloud"]
posts[grepl("data|machine learning|\\bml\\b|\\bai\\b|artificial intelligence", title), role := "data_ml"]

cat("\nLevels:\n");  print(table(posts$level))
cat("\nRoles:\n");   print(table(posts$role))

# ---- 7. Save ----
fwrite(posts[, .(id, job_title, company, search_country, level, role)],
       "data/clean/postings_clean.csv")
fwrite(skills, "data/clean/posting_skills.csv")
cat("\nSaved data/clean/postings_clean.csv and data/clean/posting_skills.csv\n")
