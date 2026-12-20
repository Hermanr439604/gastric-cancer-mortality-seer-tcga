d <- read.csv('work/seer_model_data/development.csv');v<-read.csv('work/seer_model_data/temporal_2020.csv');f<-read.csv('work/seer_model_data/nested_folds.csv')
stopifnot(identical(d$row_key,f$row_key),!anyDuplicated(f$row_key),!length(intersect(d$row_key,v$row_key)),all(d$year<2020),all(v$year==2020))
ans<-lapply(1:5,function(o){x<-readRDS(paste0('work/formal/outer',o,'.rds')); held<-f$outer==o; use<-!held
 stopifnot(all(is.na(f[[paste0('inner_',o)]][held])),all(f[[paste0('inner_',o)]][use]%in%1:5),setequal(x$oof$row_key,d$row_key[held]),x$held$n==sum(held),nrow(x$held$log)==101,length(x$inner)==5)
 for(i in 1:5){a<-f[[paste0('inner_',o)]]==i;a[is.na(a)]<-FALSE;stopifnot(!any(a&held),x$inner[[i]]$n==sum(a),nrow(x$inner[[i]]$log)==101)}
 data.frame(outer_fold=o,training_n=sum(use),training_deaths_by_1095=sum(d$event[use]==1&d$os[use]<=1095),held_n=sum(held),held_deaths_by_1095=sum(d$event[held]==1&d$os[held]<=1095),held_early_censor=sum(d$event[held]==0&d$os[held]<1095),inner_folds=5,candidates_per_partition=101)
})
write.csv(do.call(rbind,ans),'work/ijs_strengthening/cv_partition_audit.csv',row.names=FALSE)
print(do.call(rbind,ans));cat('Validated saved folds and held predictions; no model refits.\n')
