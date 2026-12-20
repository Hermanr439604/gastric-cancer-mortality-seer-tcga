if (dir.exists("work/r-library")) .libPaths(c(normalizePath("work/r-library"), .libPaths()))
library(survival)
features <- c("age","sex","T","N")
horizon <- 1095

prepare <- function(records) {
  records$sex <- factor(records$sex,c("Female","Male"))
  records$T <- factor(records$T,paste0("T",1:4))
  records$N <- factor(records$N,paste0("N",0:3))
  records
}

matrix_for <- function(d, keep) {
  model.matrix(reformulate(keep),d)[,-1,drop=FALSE]
}

mode_of <- function(label) sub("\\[.*","",label)
settings_for <- function(label) {
  mode <- mode_of(label)
  if (mode=="Enet") return(as.numeric(sub(".*α=([0-9.]+).*","\\1",label)))
  if (mode=="StepCox") return(sub(".*\\[([^]]+)\\].*","\\1",label))
  NULL
}

fit_cox <- function(training, keep, direction) {
  full_form <- reformulate(keep,response="Surv(os,event)")
  full <- coxph(full_form,data=training)
  if (is.null(direction)) return(full)
  base <- if (direction=="forward") coxph(Surv(os,event)~1,data=training) else full
  step(base, scope=list(lower=~1, upper=full_form), direction=direction, trace=0)
}

fit_gnet <- function(training, keep, alpha) {
  d <- matrix_for(training,keep)
  if (ncol(d)<2) stop("glmnet requires at least two design columns")
  glmnet::glmnet(d,Surv(training$os+1,training$event),family="cox",
                 alpha=alpha,lambda=c(.08,.04,.02,.01))
}

fit_rsf <- function(training, keep, importance=FALSE) {
  set.seed(20261116)
  randomForestSRC::rfsrc(reformulate(keep,response="Surv(os,event)"),
                          data=training[,c("os","event",keep)],ntree=100,
                          nodesize=8, importance=importance,
                          seed=20261116)
}

fit_coxboost <- function(training, keep) {
  CoxBoost::CoxBoost(training$os,training$event,matrix_for(training,keep),
                     stepno=50,penalty=100,trace=FALSE)
}

group_columns <- function(columns) {
  sub("^(sex|[TN]).*$","\\1",columns)
}

select_variables <- function(training, label) {
  mode <- mode_of(label)
  if (mode=="StepCox") {
    return(attr(terms(fit_cox(training,features,settings_for(label))),"term.labels"))
  }
  if (mode=="RSF") {
    vimp <- fit_rsf(training,features,importance=TRUE)$importance
    return(intersect(features,names(vimp)[is.finite(vimp) & vimp>0]))
  }
  coefficients <- switch(mode,
    CoxBoost=coef(fit_coxboost(training,features)),
    Lasso=as.matrix(coef(fit_gnet(training,features,alpha=1),s=.02))[,1],
    stop("unknown selection method")
  )
  intersect(features,group_columns(names(coefficients)[is.finite(coefficients)&coefficients!=0]))
}

fit_score <- function(training, keep, label) {
  mode <- mode_of(label)
  x <- matrix_for(training,keep)
  if (mode %in% c("Ridge","Lasso","Enet")) {
    alpha <- switch(mode,Ridge=0,Lasso=1,Enet=settings_for(label))
    fit <- fit_gnet(training,keep,alpha)
    return(function(new) drop(predict(fit,matrix_for(new,keep),s=.02,type="link")))
  }
  if (mode=="StepCox") {
    fit <- fit_cox(training,keep,settings_for(label))
    return(function(new) predict(fit,newdata=new,type="lp"))
  }
  if (mode=="RSF") {
    fit <- fit_rsf(training,keep)
    index <- findInterval(horizon,fit$time.interest)
    if (index==0L) stop("forest has no risk-time point before day 1095")
    return(list(native=function(new) 1-predict(fit,newdata=new)$survival[,index]))
  }
  if (mode=="CoxBoost") {
    fit <- fit_coxboost(training,keep)
    return(function(new) drop(predict(fit,newdata=matrix_for(new,keep),at.step=50,type="lp")))
  }
  if (mode=="GBM") {
    set.seed(20261116)
    old <- options(na.action="na.fail")
    on.exit(options(old))
    fit <- gbm::gbm(reformulate(keep,response="Surv(os,event)"),data=training,
                    distribution="coxph",n.trees=75,interaction.depth=2,
                    n.minobsinnode=7,verbose=FALSE)
    return(function(new) predict(fit,newdata=new,n.trees=75,type="link"))
  }
  if (mode=="plsRcox") {
    fit <- plsRcox::plsRcox(as.data.frame(x),time=training$os,event=training$event,nt=1)
    return(function(new) drop(predict(fit,newdata=as.data.frame(matrix_for(new,keep)),type="lp")))
  }
  if (mode=="SuperPC") {
    spec <- list(x=t(x),y=training$os,censoring.status=training$event,featurenames=colnames(x))
    fit <- superpc::superpc.train(spec,type="survival")
    return(function(new) {
      new_x <- matrix_for(new,keep)
      out <- superpc::superpc.predict(fit,spec,list(x=t(new_x),featurenames=colnames(new_x)),
                                       threshold=0,n.components=1)
      drop(out$v.pred)
    })
  }
  if (mode %in% c("survival - SVM","survival-SVM")) {
    d <- data.frame(os=training$os,event=training$event,x)
    fit <- survivalsvm::survivalsvm(Surv(os,event)~.,data=d,gamma.mu=1)
    return(function(new) {
      design <- as.data.frame(matrix_for(new,keep))
      # survivalsvm drops dimensions after complete-case filtering of one row.
      # Pad that call with an identical row and return the requested prediction.
      if (nrow(design)==1L) {
        paired <- drop(predict(fit,newdata=design[c(1,1),,drop=FALSE])$predicted)
        stopifnot(length(paired)==2L, abs(paired[1]-paired[2])<=1e-8)
        return(paired[1])
      }
      drop(predict(fit,newdata=design)$predicted)
    })
  }
  stop("unknown prediction method")
}

make_risk <- function(training, keep, label) {
  if (mode_of(label)=="StepCox") {
    fit <- fit_cox(training,keep,settings_for(label))
    h <- basehaz(fit,centered=TRUE)
    hz <- c(0,h$hazard)[1+findInterval(horizon,h$time)]
    return(function(new) -expm1(-hz*exp(predict(fit,newdata=new,type="lp"))))
  }
  fit <- fit_score(training,keep,label)
  if (is.list(fit)) return(fit$native)
  score <- as.numeric(fit(training[,features]))
  if (length(score)!=nrow(training) || any(!is.finite(score)) || sd(score)<=1e-12) {
    stop("score is missing, nonfinite or constant on training records")
  }
  outcome <- data.frame(os=training$os,event=training$event,score=score)
  conversion <- coxph(Surv(os,event)~score,data=outcome)
  h <- basehaz(conversion,centered=TRUE)
  hz <- c(0,h$hazard)[1+findInterval(horizon,h$time)]
  function(new) {
    raw <- as.numeric(fit(new))
    -expm1(-hz*exp(predict(conversion,newdata=data.frame(score=raw),type="lp")))
  }
}

run_check <- function(outer = 1L) {
  lines <- grep("^\\| [0-9]+ \\|",readLines("outputs/胃癌生存模型_101候选配置清单.md"),value=TRUE)
  labels <- sub("^.*`([^`]+)`.*$","\\1",lines)
  stopifnot(length(labels)==101,!anyDuplicated(labels))
  d <- prepare(read.csv("work/seer_model_data/development.csv"))
  fold <- read.csv("work/seer_model_data/nested_folds.csv")
  stopifnot(identical(d$row_key,fold$row_key))
  set.seed(20261115 + outer)
  training <- d[sample(which(fold$outer!=outer),400),]
  new <- d[sample(which(fold$outer==outer),120),features]
  stopifnot(!anyNA(training),!anyNA(new),identical(names(new),features))
  selections <- setNames(lapply(c("RSF","CoxBoost","Lasso","StepCox[forward]","StepCox[backward]","StepCox[both]"),
    function(x) tryCatch(select_variables(training,x),error=function(e)e)),
    c("RSF","CoxBoost","Lasso","StepCox[forward]","StepCox[backward]","StepCox[both]"))
  fitted <- new.env(parent=emptyenv())
  predictions <- list()
  results <- lapply(seq_along(labels),function(i) {
    label <- labels[i]
    parts <- strsplit(label," + ",fixed=TRUE)[[1]]
    keep <- if (length(parts)==2) selections[[parts[1]]] else features
    warnings <- character()
    status <- tryCatch(withCallingHandlers({
      if (inherits(keep,"error")) stop(conditionMessage(keep))
      if (length(keep)<2) stop("selector retained fewer than two input groups")
      downstream <- tail(parts,1)
      key <- paste(c(keep,downstream),collapse="|")
      attempt <- get0(key,envir=fitted,inherits=FALSE)
      if (is.null(attempt)) {
        attempt <- tryCatch({
          invisible(capture.output({
            wrapper <- make_risk(training,keep,downstream)
            risk <- as.numeric(wrapper(new))
            switched <- as.numeric(wrapper(new[rev(seq_len(nrow(new))),,drop=FALSE]))
            single <- as.numeric(wrapper(new[1,,drop=FALSE]))
            stopifnot(length(single)==1,max(abs(risk-rev(switched)))<=1e-8,
                      abs(risk[1]-single)<=1e-8)
          }))
          stopifnot(length(risk)==nrow(new),all(is.finite(risk)),all(risk>=0 & risk<=1))
          risk
        },error=function(e)e)
        assign(key,attempt,envir=fitted)
      }
      if (inherits(attempt,"error")) stop(conditionMessage(attempt))
      predictions[[as.character(i)]] <<- attempt
      "通过"
    },warning=function(w) {
      warnings <<- c(warnings,conditionMessage(w))
      invokeRestart("muffleWarning")
    }),error=function(e) conditionMessage(e))
    cat(sprintf("%03d %s: %s\n",i,label,status))
    data.frame(id=i,label=label,features=if (is.character(keep)) paste(keep,collapse=" / ") else "",
               passed=status=="通过",note=if (status=="通过") "" else status,
               warnings=paste(unique(warnings),collapse="; "))
  })
  result <- do.call(rbind,results)
  unique_count <- length(unique(lapply(predictions, function(x) round(x,10))))
  write.csv(result,sprintf("work/mime_101_checked_fold%d.csv",outer),row.names=FALSE)
  cat(sprintf("ATTEMPTED %d | PASS %d | UNIQUE PREDICTIONS %d\n",
              nrow(result),sum(result$passed),unique_count))
}

if (sys.nframe()==0) run_check(as.integer(commandArgs(trailingOnly=TRUE)[1]))
