horizon <- 1095
classify <- function(d) {
  with(d, factor(ifelse(event == 1 & os <= horizon, "death",
                        ifelse(os < horizon, "early_censor", "known_alive")),
                 levels=c("death","early_censor","known_alive")))
}
stratified_fold <- function(d, seed) {
  strata <- interaction(classify(d), d$year, drop=TRUE)
  set.seed(seed)
  result <- integer(nrow(d))
  for (group in split(seq_len(nrow(d)), strata)) {
    allocations <- rep(sample.int(5), length.out=length(group))
    result[group] <- allocations[sample.int(length(group))]
  }
  stopifnot(all(result %in% 1:5))
  result
}
main <- function() {
  d <- read.csv("work/seer_model_data/development.csv")
  val <- read.csv("work/seer_model_data/temporal_2020.csv",colClasses=c(os="NULL",event="NULL"))
  stopifnot(nrow(d)==11639,nrow(val)==942,all(d$year %in% 2010:2019),all(val$year==2020),
            !anyDuplicated(d$row_key),!anyDuplicated(val$row_key),
            !length(intersect(d$row_key,val$row_key)))
  folds <- data.frame(row_key=d$row_key,outer=stratified_fold(d,20261116))
  for (outer in 1:5) {
    use <- folds$outer != outer
    inner <- rep(NA_integer_,nrow(d))
    inner[use] <- stratified_fold(d[use,],20261116+outer)
    stopifnot(all(table(inner[use],classify(d[use,]))>0))
    folds[[paste0("inner_",outer)]] <- inner
  }
  print(addmargins(table(folds$outer,classify(d))))
  write.csv(folds,"work/seer_model_data/nested_folds.csv",row.names=FALSE)
}
if (sys.nframe()==0) main()
