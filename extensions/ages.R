# Exploratory extension. Run Rscript A.R <original work directory> <output directory>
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
dev=read.csv(file.path(root,'seer_model_data/development.csv'))
fold=read.csv(file.path(root,'seer_model_data/nested_folds.csv'))
stopifnot(identical(dev$row_key,fold$row_key),!anyDuplicated(dev$row_key),nrow(dev)==11639,all(fold$outer%in%1:5))
nm=c("TN_Cox","Cox","ML")
pr=matrix(NA_real_,nrow(dev),3,dimnames=list(NULL,nm))
for(i in 1:5){
 x=readRDS(file.path(root,paste0('formal/outer',i,'.rds')))
 idx=which(fold$outer==i)
 stopifnot(x$picked==x$proposed,identical(x$oof$row_key,dev$row_key[idx]))
 pr[idx,]=as.matrix(x$oof[nm])
}
stopifnot(all(is.finite(pr)),min(pr)>=0,max(pr)<=1)
metrics=function(z,pp){
 t=z$os;e=z$event;u=sort(unique(t));j=match(t,u)
 exit=tabulate(j,length(u));dead=tabulate(j[e==1],length(u));risk=rev(cumsum(rev(exit)))
 G=c(1,cumprod(1-(exit-dead)/pmax(1,risk-dead)))
 case=e==1&t<=1095;ctrl=t>=1095&!case
 w=numeric(length(t));w[case]=1/G[j[case]];w[ctrl]=1/G[1+sum(u<1095)]
 km=1-prod((1-dead/risk)[u<=1095])
 c(observed=km,colMeans(pp),colMeans(pp)-km,colMeans(w*(pp-case)^2))
}
p=p[,nm]
check=Reduce('+',lapply(split(seq_len(nrow(dev)),fold$outer),function(i)metrics(dev[i,],pr[i,])*length(i)/11639))
stopifnot(all(abs(tail(check,3)-c(.1962,.1901,.1901))<.000051),all(abs(tail(metrics(d,p),3)-c(.1912,.1949,.1938))<.000051))
set.seed(20261216)
res=list()
for(period in c("OOF","Temporal")){
 z=if(period=="OOF")dev else d
 pp=if(period=="OOF")pr else p
 stopifnot(!anyNA(z$age),all(z$age%in%18:90))
 groups=split(seq_len(nrow(z)),cut(z$age,c(0,64,74,Inf),labels=c("<65","65-74","75+")))
 for(gr in names(groups)){
  ix=groups[[gr]];x=z[ix,];q=pp[ix,]
  a=metrics(x,q);b=replicate(2000,{j=sample.int(nrow(x),replace=TRUE);metrics(x[j,],q[j,])})
  stopifnot(all(is.finite(b)))
  res[[length(res)+1]]=data.frame(period,gr,N=nrow(x),deaths=sum(x$event==1&x$os<=1095),early=sum(x$event==0&x$os<1095),risk=sum(x$os>=1095),km=a[1],model=nm,mean=a[2:4],delta=a[5:7],low=apply(b[5:7,],1,quantile,.025),high=apply(b[5:7,],1,quantile,.975),Brier=a[8:10],row.names=NULL)
 }
}
write.csv(do.call(rbind,res),file.path(out,"age.csv"),row.names=FALSE)
capture.output(sessionInfo(),file=file.path(out,"A_session.txt"))
