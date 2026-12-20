source("work/formal/run.R")
library(jsonlite)
models <- c("KM","TN_Cox","Cox","ML")
result_path <- "work/formal/"

fit_quiet <- function(...) {
  invisible(capture.output(fit <- fit_label(...)))
  fit
}

auc_ipcw <- function(p,w) {
  idx <- match(p,sort(unique(p)))
  grouped <- rowsum(cbind(case=w$w*w$case,control=w$w*w$control),idx,reorder=TRUE)
  cases <- grouped[,"case"]
  controls <- grouped[,"control"]
  sum(cases*(cumsum(controls)-controls/2))/(sum(cases)*sum(controls))
}

score_matrix <- function(records,p,slopes=FALSE) {
  w <- weights_at(records)
  km <- 1-summary(survfit(Surv(os,event)~1,data=records),times=horizon)$surv
  bs <- colMeans((p-w$y)^2*w$w)
  auc <- apply(p,2,auc_ipcw,w=w)
  stats <- c(bs, auc, colMeans(p), observed=km, delta_Brier=bs["ML"]-bs["Cox"],
    delta_Brier_age_sex=bs["Cox"]-bs["TN_Cox"], delta_AUC=auc["ML"]-auc["Cox"],
    cal_gap_Cox=mean(p[,"Cox"])-km, cal_gap_ML=mean(p[,"ML"])-km)
  if (!slopes) return(stats)
  gradients <- vapply(c("Cox","ML"),function(name) {
    logit <- qlogis(pmin(1-1e-7,pmax(1e-7,p[,name])))
    unname(coef(glm(w$y~logit,weights=w$w,family=quasibinomial()))[2])
  },numeric(1))
  c(stats,setNames(gradients,paste0("calibration_slope_",names(gradients))))
}

calibration <- function(records,p,grids=NULL) {
  w <- weights_at(records)
  wanted <- c("Cox","ML")
  do.call(rbind,lapply(wanted,function(name) {
    prob <- pmin(1-1e-7,pmax(1e-7,p[,name]))
    if (length(unique(prob))<5) stop("Insufficient unique risks for calibration spline")
    z <- qlogis(prob)
    mod <- glm(w$y~ns(z,df=3),weights=w$w,family=quasibinomial())
    if (is.null(grids)) grid <- seq(quantile(prob,.02),quantile(prob,.98),length.out=60) else
      grid <- grids[[name]]
    data.frame(model=name,predicted=grid,
               observed=predict(mod,newdata=data.frame(z=qlogis(grid)),type="response"))
  }))
}

main <- function() {
  outer <- lapply(1:5,function(i) readRDS(paste0(result_path,"outer",i,".rds")))
  held <- lapply(outer,`[[`,"held")
  ranking <- rank_on(held)
  log <- do.call(rbind,lapply(outer,function(o) do.call(rbind,c(lapply(o$inner,`[[`,"log"),list(o$held$log)))))
  stopifnot(nrow(log)==3030)
  signatures <- vapply(seq_along(labels),function(i)
    digest::digest(round(unlist(lapply(held,function(x) x$prediction[,i])),10),
                   algo="sha256"), character(1))
  rank_table <- data.frame(id=seq_along(labels),configuration=labels,eligible=ranking$eligible,
                           prediction_group=match(signatures,unique(signatures)),
                           five_fold_brier=ranking$score)
  rank_table <- rank_table[ranking$order,]
  write.csv(rank_table,paste0(result_path,"ranking_development.csv"),row.names=FALSE)
  write.csv(log,paste0(result_path,"candidate_fit_log.csv"),row.names=FALSE)
  oof <- do.call(rbind,lapply(outer,`[[`,"oof"))
  oof <- oof[match(d$row_key,oof$row_key),]
  stopifnot(identical(oof$row_key,d$row_key),!anyNA(oof))
  outer_status <- data.frame(outer=1:5,
    within_outer_winner=vapply(outer,function(x) labels[x$picked],character(1)),
    pre_refit_winner=vapply(outer,function(x) labels[x$proposed],character(1)),
    n_assess=vapply(held,`[[`,numeric(1),"n"))
  oof_n <- vapply(held,`[[`,numeric(1),"n")
  by_fold <- sapply(1:5,function(i) {
    idx <- fold$outer==i
    score_matrix(d[idx,],as.matrix(oof[idx,models]))
  })
  nested_point <- drop(by_fold %*% (oof_n/sum(oof_n)))
  names(nested_point) <- rownames(by_fold)
  write.csv(outer_status,paste0(result_path,"outer_selection.csv"),row.names=FALSE)

  locked <- NULL
  skipped <- character()
  for (id in ranking$order[ranking$eligible[ranking$order]]) {
    attempt <- tryCatch(fit_quiet(d,labels[id]),error=function(e)e)
    check <- tryCatch(if (is.function(attempt)) validate_risk(attempt(d[1:32,features]),32)
                      else stop(conditionMessage(attempt)),error=function(e)e)
    if (inherits(check,"error")) {
      skipped <- c(skipped,paste(labels[id],conditionMessage(check),sep=": "))
      next
    }
    locked <- c(setNames(lapply(models[1:3],function(n) fit_reference(d,n)),models[1:3]),list(ML=attempt))
    break
  }
  stopifnot(!is.null(locked))
  winner <- labels[id]
  saveRDS(list(winner=winner,fit=locked,rank=ranking$score[id],skipped=skipped,horizon=horizon),
          paste0(result_path,"locked_model_restricted.rds"))
  writeLines(c(winner,skipped),paste0(result_path,"model_lock.txt"))
  cox_env <- environment(locked$Cox)
  cox_fit <- cox_env$fit
  cox_meta <- list(
    formula=paste(deparse(formula(cox_fit)),collapse=" "),
    centered_baseline_hazard=cox_env$hz,
    coefficients=as.list(coef(cox_fit)),
    design_center=as.list(cox_fit$means),
    prediction_transform=paste(deparse(attr(cox_fit$terms,"predvars")),collapse=" "),
    age_definition="Age in years at diagnosis; 90+ coded at 90",
    horizon_days=horizon
  )
  write_json(cox_meta,paste0(result_path,"cox_reproduction.json"),pretty=TRUE,auto_unbox=TRUE)
  profiles <- prepare(expand.grid(age=c(45L,65L,80L),sex=c("Female","Male"),
    T=c("T1","T3","T4"),N=c("N0","N1","N3"),KEEP.OUT.ATTRS=FALSE))
  checks <- sapply(locked,function(f) validate_risk(f(profiles),nrow(profiles)))
  write.csv(cbind(profiles,checks),paste0(result_path,"synthetic_prediction_checks.csv"),row.names=FALSE)
  cat("LOCKED",winner,"\n")

  v <- prepare(read.csv("work/seer_model_data/temporal_2020.csv"))
  stopifnot(nrow(v)==942,all(v$year==2020),!length(intersect(d$row_key,v$row_key)))
  p <- sapply(locked,function(f) validate_risk(f(v[,features]),nrow(v)))
  point <- score_matrix(v,p,slopes=TRUE)
  cal <- calibration(v,p)
  grids <- split(cal$predicted,cal$model)
  set.seed(20261118)
  boot_rows <- replicate(2000L,sample.int(nrow(v),replace=TRUE))
  bootstrap <- lapply(seq_len(ncol(boot_rows)),function(i) {
    ix <- boot_rows[,i]
    estimate <- score_matrix(v[ix,],p[ix,,drop=FALSE],slopes=TRUE)
    curve <- if(i<=500) calibration(v[ix,],p[ix,,drop=FALSE],grids)$observed else NULL
    list(metric=estimate,curve=curve)
  })
  boot <- do.call(cbind,lapply(bootstrap,`[[`,"metric"))
  ci <- t(apply(boot,1,quantile,probs=c(.025,.975)))
  curve_ci <- t(apply(do.call(cbind,lapply(bootstrap[1:500],`[[`,"curve")),1,quantile,probs=c(.025,.975)))
  cal$lower <- curve_ci[,1]
  cal$upper <- curve_ci[,2]
  measures <- c(paste0("Brier_",models),paste0("AUC_",models),paste0("risk_",models),
                "observed_KM_risk","Brier_ML_minus_Cox","Brier_Cox_minus_TN_Cox","AUC_ML_minus_Cox",
                "calibration_gap_Cox","calibration_gap_ML","calibration_slope_Cox","calibration_slope_ML")
  table <- data.frame(metric=measures,estimate=as.numeric(point),lower=ci[,1],upper=ci[,2])
  write.csv(table,paste0(result_path,"temporal_performance.csv"),row.names=FALSE)
  write.csv(cal,paste0(result_path,"temporal_calibration.csv"),row.names=FALSE)

  compare <- function(name,dev,val) {
    drop <- function(x) droplevels(x)
    dev <- drop(dev)
    for (feature in c("T","N","sex")) val[[feature]] <- factor(val[[feature]],levels(dev[[feature]]))
    stopifnot(!anyNA(val[,features]))
    fit <- list(KM=fit_reference(dev,"KM"),TN_Cox=fit_reference(dev,"TN_Cox"),
                Cox=fit_reference(dev,"Cox"),ML=fit_quiet(dev,winner))
    pr <- sapply(fit,function(f) validate_risk(f(val[,features]),nrow(val)))
    s <- score_matrix(val,pr)
    set.seed(20261118)
    diffs <- replicate(1000L,{
      ix <- sample.int(nrow(val),replace=TRUE)
      score_matrix(val[ix,],pr[ix,,drop=FALSE])[14]
    })
    ci <- quantile(diffs,c(.025,.975))
    data.frame(sensitivity=name,n_dev=nrow(dev),n_val=nrow(val),
               brier_Cox=s[3],brier_ML=s[4],delta=s[14],lower=ci[1],upper=ci[2])
  }
  fixed <- function(x) x[startsWith(x$date_flag,"Complete dates"),]
  strict <- function(x) x[x$site %in% 161:166,]
  coarse <- function(x) {
    x$T<-factor(ifelse(x$T %in% c("T1","T2"),"T1–2","T3–4"))
    x$N<-factor(ifelse(x$N=="N0","N0","N+"))
    x
  }
  scenarios <- list(
    list("Exclude 2016–2017 from training",d[!d$year %in% c(2016,2017),],v),
    list("Specified non-cardia sites",strict(d),strict(v)),
    list("Complete survival dates",fixed(d),fixed(v)),
    list("Coarse T and N categories",coarse(d),coarse(v))
  )
  sensitivity <- do.call(rbind,lapply(scenarios,function(s) tryCatch(
    transform(compare(s[[1]],s[[2]],s[[3]]),error=""),error=function(e)
      data.frame(sensitivity=s[[1]],n_dev=nrow(s[[2]]),n_val=nrow(s[[3]]),
                 brier_Cox=NA,brier_ML=NA,delta=NA,lower=NA,upper=NA,error=conditionMessage(e)))))
  write.csv(sensitivity,paste0(result_path,"sensitivity.csv"),row.names=FALSE)

  key <- function(x) do.call(paste,c(unname(as.list(x)),sep="|"))
  set.seed(20261119)
  bg <- d[sample.int(nrow(d),128),features]
  vp <- v[,features]
  space <- expand.grid(age=sort(unique(c(bg$age,vp$age))),
                       sex=levels(vp$sex), T=levels(vp$T), N=levels(vp$N),
                       KEEP.OUT.ATTRS=FALSE)
  space <- prepare(space)
  lookup <- setNames(validate_risk(locked$ML(space),nrow(space)),key(space))
  subsets <- as.matrix(expand.grid(rep(list(c(FALSE,TRUE)),4)))
  shap_one <- function(i) {
    val <- apply(subsets,1,function(set) {
      h <- bg
      for (nm in features[set]) h[[nm]] <- rep(vp[[nm]][i],nrow(h))
      mean(lookup[key(h)])
    })
    vapply(seq_along(features),function(j) {
      before <- which(!subsets[,j])
      after <- before+2^(j-1)
      sum((val[after]-val[before])/(4*choose(3,rowSums(subsets)[before])))
    },numeric(1))
  }
  shap <- t(vapply(seq_len(nrow(vp)),shap_one,numeric(4)))
  colnames(shap) <- features
  baseline <- mean(lookup[key(bg)])
  error <- max(abs(p[,"ML"]-baseline-rowSums(shap)))
  stopifnot(error<1e-8)
  write.csv(data.frame(variable=features,mean_abs=colMeans(abs(shap)),mean=colMeans(shap)),
            paste0(result_path,"shap_importance.csv"),row.names=FALSE)
  # Plot input stays in work/ alongside restrictions; no person-level output delivery.
  write.csv(data.frame(vp,setNames(as.data.frame(shap),paste0(features,".shap")),check.names=FALSE),paste0(result_path,"shap_private.csv"),row.names=FALSE)
  positions <- vapply(c(.5,.9),function(q) which.min(abs(p[,"ML"]-quantile(p[,"ML"],q))),integer(1))
  examples <- do.call(rbind,lapply(seq_along(positions),function(i)
    data.frame(case=c("Median predicted risk","90th percentile risk")[i],
               feature=features,phi=as.numeric(shap[positions[i],]),baseline=baseline,
               probability=p[positions[i],"ML"])))
  write.csv(examples,paste0(result_path,"shap_examples_private.csv"),row.names=FALSE)
  write.csv(data.frame(model=rep(c("Cox","ML"),each=nrow(p)),risk=c(p[,"Cox"],p[,"ML"])),
            paste0(result_path,"risk_private.csv"),row.names=FALSE)
  status <- list(winner=winner,n_dev=nrow(d),n_validation=nrow(v),
    dev_status=as.list(table(classify(d))),validation_status=as.list(table(classify(v))),
    eligible=sum(ranking$eligible),pairs=nrow(log),fit_errors=sum(nzchar(log$error)),
    all_split_success=sum(!seq_along(labels) %in% log$id[nzchar(log$error)]),
    final_retries=skipped,selected_oof=as.list(as.numeric(nested_point)),
    shap_max_error=error,shap_baseline=baseline,
    equivalence_groups=length(unique(signatures)))
  write_json(status,paste0(result_path,"summary.json"),pretty=TRUE,auto_unbox=TRUE)
  print(table)
  print(sensitivity)
  cat("DONE validation SHAP\n")
}
main()
