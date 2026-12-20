source("work/smoke_101_seer.R")
source("work/prepare_folds.R")
library(splines)
options(rf.cores=2)
base_fit_score <- fit_score
fit_score <- function(training, keep, label) {
  # Bound the memory and runtime of the dense SVM fit within each training split.
  if (grepl("SVM",label,fixed=TRUE) && nrow(training)>600L) {
    set.seed(20261116)
    strata <- split(seq_len(nrow(training)),classify(training))
    subset <- unlist(lapply(strata,function(i) i[sample.int(length(i),ceiling(length(i)*600/nrow(training)))]))
    training <- training[sort(subset),]
  }
  base_fit_score(training,keep,label)
}
d <- prepare(read.csv("work/seer_model_data/development.csv"))
fold <- read.csv("work/seer_model_data/nested_folds.csv")
stopifnot(identical(d$row_key,fold$row_key))
lines <- grep("^\\| [0-9]+ \\|",readLines("outputs/胃癌生存模型_101候选配置清单.md"),value=TRUE)
labels <- vapply(strsplit(lines,intToUtf8(96),fixed=TRUE),`[`,character(1),2)
stopifnot(length(labels)==101,!anyDuplicated(labels))
parts <- strsplit(labels," + ",fixed=TRUE)
selectors <- unique(vapply(parts[lengths(parts)==2],`[`,character(1),1))

weights_at <- function(records) {
  times <- sort(unique(records$os))
  ix <- match(records$os,times)
  exits <- tabulate(ix,nbins=length(times))
  deaths <- tabulate(ix[records$event==1],nbins=length(times))
  at_risk <- rev(cumsum(rev(exits)))
  censor <- exits-deaths
  denom <- at_risk-deaths
  g <- c(1,cumprod(1-censor/pmax(1,denom)))
  case <- records$event==1 & records$os<=horizon
  control <- records$os>=horizon & !case
  prob <- g[1+sum(times<horizon)]
  stopifnot(prob>0,all(g[ix[case]]>0),any(case),any(control))
  w <- numeric(nrow(records))
  w[case] <- 1/g[ix[case]]
  w[control] <- 1/prob
  list(y=as.integer(case),case=case,control=control,w=w)
}

validate_risk <- function(p,n) {
  p <- as.numeric(p)
  if(length(p)!=n || any(!is.finite(p)) || any(p<0|p>1)) stop("Invalid horizon probability")
  p
}

fit_label <- function(training, label, keep=NULL) {
  choice <- strsplit(label," + ",fixed=TRUE)[[1]]
  if (is.null(keep)) keep <- if (length(choice)==2) select_variables(training,choice[1]) else features
  if (inherits(keep,"error")) stop(conditionMessage(keep))
  keep <- intersect(features,keep)
  if (length(keep)<2) stop("Fewer than two retained variable groups")
  make_risk(training,keep,tail(choice,1))
}

fit_reference <- function(training, which) {
  if (which=="KM") {
    km <- 1-summary(survfit(Surv(os,event)~1,data=training),times=horizon)$surv
    return(function(new) rep(km,nrow(new)))
  }
  f <- if (which=="TN_Cox") Surv(os,event)~T+N else Surv(os,event)~ns(age,3)+sex+T+N
  fit <- coxph(f,data=training,x=TRUE,y=TRUE)
  bh <- basehaz(fit,centered=TRUE)
  hz <- c(0,bh$hazard)[1+findInterval(horizon,bh$time)]
  model <- function(new) -expm1(-hz*exp(predict(fit,newdata=new,type="lp")))
  direct <- 1-summary(survfit(fit,newdata=training[1:5,]),times=horizon)$surv
  stopifnot(max(abs(model(training[1:5,])-direct))<1e-8)
  model
}

run_split <- function(training, assess, note) {
  sel <- setNames(lapply(selectors,function(label) tryCatch(
    select_variables(training,label), error=function(e)e)),selectors)
  x <- assess[,features]
  metrics <- weights_at(assess)
  cache <- new.env(parent=emptyenv())
  predictions <- matrix(NA_real_,nrow(assess),length(labels),dimnames=list(NULL,labels))
  journal <- vector("list",length(labels))
  for (i in seq_along(labels)) {
    z <- parts[[i]]
    keep <- if (length(z)==2) sel[[z[1]]] else features
    held_warnings <- character()
    failure <- ""
    if (inherits(keep,"error")) {
      failure <- conditionMessage(keep)
      keep <- character()
    } else {
      keep <- intersect(features,keep)
      tag <- paste(c(keep,tail(z,1)),collapse="|")
      cached <- get0(tag,envir=cache,inherits=FALSE)
      if (is.null(cached)) {
        attempt <- tryCatch(withCallingHandlers({
          invisible(capture.output(
            p <- validate_risk(fit_label(training,labels[i],keep)(x),nrow(x))
          ))
          p
        },warning=function(w) {
          held_warnings <<- c(held_warnings,conditionMessage(w))
          if (grepl("did not converge|ran out of iterations|infinite coefficient",conditionMessage(w),ignore.case=TRUE)) stop(conditionMessage(w))
          invokeRestart("muffleWarning")
        }),error=function(e)e)
        cached <- list(value=attempt,warnings=unique(held_warnings))
        assign(tag,cached,envir=cache)
      }
      held_warnings <- cached$warnings
      if (inherits(cached$value,"error")) failure <- conditionMessage(cached$value) else
        predictions[,i] <- cached$value
    }
    journal[[i]] <- data.frame(split=note,id=i,configuration=labels[i],
                               selected=paste(keep,collapse=";"),error=failure,
                               warnings=paste(held_warnings,collapse="; "))
  }
  errors <- colMeans((predictions-metrics$y)^2*metrics$w)
  cat(note,"n_train",nrow(training),"n_assess",nrow(assess),"success",sum(is.finite(errors)),"\n")
  list(brier=errors,n=nrow(assess),prediction=predictions,log=do.call(rbind,journal))
}
rank_on <- function(folds) {
  values <- do.call(rbind,lapply(folds,function(x) x$brier))
  n <- vapply(folds,function(x) x$n,numeric(1))
  eligible <- colSums(is.finite(values))==nrow(values)
  score <- rep(NA_real_,ncol(values))
  score[eligible] <- drop(crossprod(n,values[,eligible,drop=FALSE]))/sum(n)
  ranked <- order(round(score,10),lengths(parts),seq_along(labels),na.last=TRUE)
  stopifnot(is.finite(score[ranked[1]]))
  list(best=ranked[1],score=score,eligible=eligible,order=ranked)
}

run_outer <- function(o) {
  inner <- fold[[paste0("inner_",o)]]
  id <- which(fold$outer!=o)
  attempts <- lapply(1:5,function(i) {
    take <- id[inner[id]==i]
    run_split(d[setdiff(id,take),],d[take,],sprintf("outer%d-inner%d",o,i))
  })
  search <- rank_on(attempts)
  idx <- which(fold$outer==o)
  held <- run_split(d[id,],d[idx,],sprintf("outer%d-held",o))
  picked <- search$order[is.finite(search$score[search$order]) & is.finite(held$brier[search$order])]
  stopifnot(length(picked)>0)
  selected <- picked[1]
  baseline <- sapply(c("KM","TN_Cox","Cox"),function(name) fit_reference(d[id,],name)(d[idx,features]))
  oof <- data.frame(row_key=d$row_key[idx],baseline,ML=held$prediction[,selected])
  saveRDS(list(o=o,inner=lapply(attempts,function(a) a[c("brier","n","log")]),
               held=held,picked=selected,proposed=search$best,oof=oof),
          sprintf("work/formal/outer%d.rds",o))
  cat("DONE outer",o,labels[selected],"\n")
}

args <- commandArgs(trailingOnly=TRUE)
if (length(args)==1) run_outer(as.integer(args))
