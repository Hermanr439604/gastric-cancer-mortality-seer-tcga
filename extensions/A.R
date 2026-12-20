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
score=function(ix){
 time=d$os[ix];event=d$event[ix]; times=sort(unique(time)); i=match(time,times)
 exits=tabulate(i,length(times)); deaths=tabulate(i[event==1],length(times))
 G=c(1,cumprod(1-(exits-deaths)/pmax(1,rev(cumsum(rev(exits)))-deaths)))
 case=event==1 & time<=1095;ctrl=time>=1095 & !case
 w=numeric(length(ix));w[case]=1/G[i[case]];w[ctrl]=1/G[1+sum(times<1095)]
 loss=colMeans(w*(p[ix,]-case)^2)
 diff=function(x) {a=abs(x)*100;c(median=median(a),p90=unname(quantile(a,.9)),pct5=100*mean(a>=5),pct10=100*mean(a>=10))}
 c(loss,GBM_vs_TN=unname(loss['ML']-loss['TN_Cox']),GBM_Cox=diff(p[ix,'ML']-p[ix,'Cox']),Cox_TN=diff(p[ix,'Cox']-p[ix,'TN_Cox']))
}
v=score(seq_len(nrow(d)));print(v)
stopifnot(max(abs(v[c('TN_Cox','Cox','ML')]-c(.191213280936202,.194885162260032,.193820407060194)))<1e-12)
set.seed(20261216);boot=replicate(2000,score(sample.int(nrow(d),replace=TRUE)))
savecsv=function(x,file)write.csv(x,file.path(out,file),row.names=FALSE)
savecsv(data.frame(metric=names(v),estimate=v, t(apply(boot,1,quantile,c(.025,.975))),check.names=FALSE),'paired.csv')
gaps=cbind(GBM_Cox=100*abs(p[,'ML']-p[,'Cox']),Cox_TN=100*abs(p[,'Cox']-p[,'TN_Cox']))
savecsv(data.frame(percentile=0:100,apply(gaps,2,quantile,(0:100)/100)),'quantiles.csv')
readtab=function(name)read.delim(file.path(root,'external',name),comment.char='#',quote='',na.strings=c('','NA'))
s=readtab('tcga_pub_data_clinical_sample.txt');l=readtab('tcga_pub_data_clinical_patient.txt')
t=read.csv(file.path(root,'external/tcga_matched_restricted.csv'))
stopifnot(nrow(t)==107,!anyDuplicated(t$id),!anyDuplicated(s$PATIENT_ID),!anyDuplicated(l$PATIENT_ID),all(t$id%in%s$PATIENT_ID),all(t$id%in%l$PATIENT_ID))
m=s$MOLECULAR_SUBTYPE[match(t$id,s$PATIENT_ID)];h=l$LAUREN_CLASS[match(t$id,l$PATIENT_ID)]
stopifnot(all(m%in%c('EBV','MSI','CIN','GS')),all(is.na(h)|h%in%c('Diffuse','Mixed','Intestinal')))
f=table(subtype=m,Lauren=ifelse(is.na(h),'Missing',h));print(f);savecsv(data.frame(subtype=rownames(f),unclass(f)),'subtypes.csv')
g=table(paste(t$T,t$N),m);print(g); print(c(strata=nrow(g),multi=sum(rowSums(g>0)>1),patients=sum(g[rowSums(g>0)>1,])))
savecsv(data.frame(staging=rownames(g),unclass(g)),'staging.csv')
tab=table(factor(m=='GS',c(TRUE,FALSE)),factor(h=='Diffuse',c(TRUE,FALSE)));print(tab);z=fisher.test(tab);print(z)
savecsv(data.frame(OR=unname(z$estimate),lo=z$conf.int[1],hi=z$conf.int[2],p=z$p.value),'fisher.csv')
capture.output(sessionInfo(),file=file.path(out,'session.txt'))
# Further descriptive checks selected after initial summary.
pairs=sum(choose(rowSums(g),2)); discord=pairs-sum(choose(g,2))
cat('pairs and discordant',pairs,discord,'\n')
known=!is.na(h)
x=table(factor(m[known]=='GS',c(TRUE,FALSE)),factor(h[known]=='Diffuse',c(TRUE,FALSE)),factor(paste(t$T,t$N)[known]))
ix=apply(x,3,function(a) all(rowSums(a)>0)&all(colSums(a)>0))
mh=mantelhaen.test(x[,,ix],exact=TRUE);print(mh)
rho=s$RHOA_MUTATION[match(t$id,s$PATIENT_ID)]
print(table(m,rho,useNA='ifany'))
savecsv(data.frame(pairs,discord,informative=sum(ix),cases=sum(x[,,ix]),conditionalOR=as.numeric(mh$estimate),low=mh$conf.int[1],high=mh$conf.int[2]),'within_stage.csv')
savecsv(data.frame(table(subtype=m,RHOA=rho,useNA='ifany')),'rho.csv')
for(miss in c(TRUE,FALSE)){
 hh=ifelse(is.na(h),miss,h=='Diffuse')
 print(table(m=='GS',hh))
}
# Descriptive case mix comparison, no significance tests.
dev=read.csv(file.path(root,'seer_model_data/development.csv'))
summ=function(x){
 stopifnot(!anyNA(x[,c("age","sex","T","N","os","event")]))
 catvars=cbind(Male=x$sex=='Male',sapply(paste0('T',1:4),function(z)x$T==z),sapply(paste0('N',0:3),function(z)x$N==z),Early_censor=x$event==0 & x$os<1095)
 c(n=nrow(x),age=mean(x$age),sd=sd(x$age),colSums(catvars))
}
mix=sapply(list(Development=dev,Temporal=d,TCGA=t),summ)
smd=function(x,y){
 a=x[-(1:3)]/x[1];b=y[-(1:3)]/y[1]
 c(NA,(x[2]-y[2])/sqrt((x[3]^2+y[3]^2)/2),NA,(a-b)/sqrt((a*(1-a)+b*(1-b))/2))
}
savecsv(data.frame(variable=rownames(mix),mix,SMD=smd(mix[,3],mix[,2])),'mix.csv')
