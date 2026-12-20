# Exploratory extension. Run Rscript bounds.R <original work directory> <output directory>
args=commandArgs(TRUE); root=args[1]; out=args[2];dir.create(out,showWarnings=FALSE,recursive=TRUE)
.libPaths(c(file.path(root,'r-library'),.libPaths()));library(survival);library(splines);loadNamespace('gbm')
features=c("age","sex","T","N"); horizon=1095
matrix_for=function(d,keep) model.matrix(reformulate(keep),d)[,-1,drop=FALSE]
d=read.csv(file.path(root,'seer_model_data/temporal_2020.csv'))
d$sex=factor(d$sex,c("Female","Male"));d$T=factor(d$T,paste0("T",1:4));d$N=factor(d$N,paste0("N",0:3))
lock=readRDS(file.path(root,'formal/locked_model_restricted.rds'))
stopifnot(nrow(d)==942,!anyDuplicated(d$row_key),lock$winner=='GBM',lock$horizon==1095)
p=sapply(lock$fit,function(f)as.numeric(f(d[,features])))
print(colnames(p));stopifnot(all(is.finite(p)),min(p)>=0,max(p)<=1)
# Deterministic complete-outcome bounds, without IPCW. Fixed predictions.
stopifnot(all(d$event%in%0:1),all(d$os>=0),!anyNA(d$age))
case=d$event==1 & d$os<=1095;u=d$event==0 & d$os<1095
stopifnot(sum(case)==347,sum(u)==37,all(c("ML","Cox","TN_Cox")%in%colnames(p)))
rr=list();bb=list()
for(gr in c("All","<65","65-74","75+")){
 i=switch(gr,All=rep(TRUE,nrow(d)),"<65"=d$age<65,"65-74"=d$age>=65 & d$age<75,"75+"=d$age>=75)
 q=p[i,c('TN_Cox','Cox','ML')];y=case[i];m=u[i]
 lo=mean(y);hi=mean(y|m)
 rr[[gr]]=data.frame(group=gr,model=colnames(q),n=sum(i),risk_min=lo,risk_max=hi,error_min=colMeans(q)-hi,error_max=colMeans(q)-lo)
 for(pair in list(c('ML','Cox'),c('Cox','TN_Cox'))){
  a=q[,pair[1]];b=q[,pair[2]]
  l0=(a-y)^2-(b-y)^2;l1=(a-(y|m))^2-(b-(y|m))^2
  stopifnot(all(abs(l0-l1-2*(a-b)*m)<1e-12))
  bb[[length(bb)+1]]=data.frame(group=gr,contrast=paste(pair,collapse="-"),lower=mean(pmin(l0,l1)),upper=mean(pmax(l0,l1)))
 }
}
write.csv(do.call(rbind,rr),file.path(out,"bounds.csv"),row.names=FALSE)
write.csv(do.call(rbind,bb),file.path(out,"loss.csv"),row.names=FALSE)
