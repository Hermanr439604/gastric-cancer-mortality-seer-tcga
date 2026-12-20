.libPaths(c(normalizePath('work/r-library'),.libPaths()))
library(survival);library(splines);loadNamespace('gbm');library(jsonlite)
source('work/smoke_101_seer.R')
models<-c('KM','TN_Cox','Cox','ML')
for(file in c('work/formal/run.R','work/formal/finish.R')){
 for(e in parse(file))if(is.call(e)&&as.character(e[[1]])=='<-'&&as.character(e[[2]])%in%c('weights_at','validate_risk','auc_ipcw','score_matrix'))eval(e)
}
locked<-readRDS('work/formal/locked_model_restricted.rds');stopifnot(locked$winner=='GBM',locked$horizon==1095)
ans<-list()
for(cohort in c('temporal','tcga')){
 records<-prepare(read.csv(if(cohort=='temporal') 'work/seer_model_data/temporal_2020.csv' else 'work/external/tcga_matched_restricted.csv'))
 p<-sapply(locked$fit,function(f)validate_risk(f(records[,features]),nrow(records)))
 z<-score_matrix(records,p)
 labels<-c(paste0('Brier_',models),paste0('AUC_',models),paste0('risk_',models),'observed_KM_risk','Brier_ML_minus_Cox','Brier_Cox_minus_TN_Cox','AUC_ML_minus_Cox','calibration_gap_Cox','calibration_gap_ML')
 point<-setNames(as.numeric(z),labels)
 ref<-read.csv(if(cohort=='temporal') 'work/formal/temporal_performance.csv' else 'work/external/tcga_exploratory_metrics.csv')
 delta<-max(abs(point-ref$estimate[match(names(point),ref$metric)]))
 stopifnot(delta<1e-12)
 ans[[cohort]]<-list(n=nrow(records),max_point_estimate_difference=delta,gbm_brier=unname(point['Brier_ML']),cox_brier=unname(point['Brier_Cox']),gbm_minus_cox=unname(point['Brier_ML_minus_Cox']),death_by_1095=sum(records$event==1&records$os<=1095),earlier_censoring=sum(records$event==0&records$os<1095),at_risk_before_horizon=sum(records$os>=1095))
}
ans$bootstrap='Original paired-bootstrap intervals retained; no bootstrap rerun in this reporting revision.'
ans$new_model_fits<-0
write_json(ans,'work/ijs_strengthening/locked_metric_audit.json',pretty=TRUE,auto_unbox=TRUE);print(ans)
