# Post hoc, descriptive. Same local work directory as A.R. Never export case identifiers.
args=commandArgs(TRUE);root=args[1];out=args[2];dir.create(out,recursive=TRUE,showWarnings=FALSE)
.libPaths(c(file.path(root,'r-library'),.libPaths()))
library(splines);library(survival);loadNamespace("gbm")
features=c("age","sex","T","N"); horizon=1095
matrix_for=function(d,keep) model.matrix(reformulate(keep),d)[,-1,drop=FALSE]
s=read.delim(file.path(root,'external/tcga_pub_data_clinical_sample.txt'),comment.char='#',quote='',na.strings=c('','NA'))
t=read.csv(file.path(root,'external/tcga_matched_restricted.csv'))
stopifnot(nrow(t)==107,!anyDuplicated(t$id),!anyDuplicated(s$PATIENT_ID),all(t$id%in%s$PATIENT_ID))
s=s[match(t$id,s$PATIENT_ID),];hi=s$MSI_STATUS=='MSI-H'
stopifnot(all(s$MSI_STATUS%in%c('MSI-H','MSI-L','MSS')),sum(hi)==27,all(hi==(s$MOLECULAR_SUBTYPE=='MSI')))
t$sex=factor(t$sex,c("Female","Male"));t$T=factor(t$T,paste0("T",1:4));t$N=factor(t$N,paste0("N",0:3))
lock=readRDS(file.path(root,'formal/locked_model_restricted.rds'))
stopifnot(lock$winner=='GBM',lock$horizon==1095)
p=sapply(lock$fit,function(f)as.numeric(f(t[,features])))
stopifnot(all(is.finite(p)),min(p)>=0,max(p)<=1,round(mean(p[,'ML']),3)==.452)
g=paste(t$T,t$N);mask=outer(g,g,'==')&outer(hi,hi,'!=')
compare=function(model,cut){
 ok=mask & abs(outer(p[,model],p[,model],'-'))<=cut
 # Count each index case once. A comparator can qualify for more than one index case.
 anymatch=rowSums(ok)>0
 check=sapply(which(hi),function(i) any(!hi & g==g[i] & abs(p[i,model]-p[,model])<=cut))
 stopifnot(all(check==anymatch[hi]))
 data.frame(model=model,cut=cut,high=sum(anymatch&hi),other=sum(anymatch&!hi))
}
r=do.call(rbind,lapply(c('ML','Cox'),function(x) do.call(rbind,lapply(c(.025,.05,.10,1),function(y)compare(x,y)))))
write.csv(r,file.path(out,'overlap.csv'),row.names=FALSE)
summ=function(ix){
 x=s[ix,];q=function(v)unname(quantile(v,c(.25,.5,.75),na.rm=TRUE))
 l=x$ESTIMATED_LEUKOCYTE_PERCENTAGE;b=x$TMB_NONSYNONYMOUS;z=x$MLH1_SILENCING
 stopifnot(is.logical(z),all(l>=0&l<=1,na.rm=TRUE),all(b>=0,na.rm=TRUE))
 c(n=nrow(x),MLH1_evaluable=sum(!is.na(z)),silenced=sum(z,na.rm=TRUE),tmb_n=sum(!is.na(b)),setNames(q(b),c('tmb25','tmb50','tmb75')),leuk_n=sum(!is.na(l)),setNames(q(l),c('leuk25','leuk50','leuk75')))
}
r=rbind(MSI_H=summ(hi),MSI_L_MSS=summ(!hi),MSI_L_MSS_excluding_EBV=summ(!hi&s$MOLECULAR_SUBTYPE!='EBV'))
write.csv(data.frame(group=rownames(r),r),file.path(out,'markers.csv'),row.names=FALSE)
