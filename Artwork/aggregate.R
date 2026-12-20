# Run only in the authorized local workspace containing the original analysis.
a=commandArgs(TRUE);root=a[1];out=a[2]
s=read.csv(file.path(root,"formal","shap_private.csv"))
d=read.csv(file.path(root,"formal","risk_private.csv"))
stopifnot(nrow(s)==942,all(table(d$model)==942))
dens=function(x,id,from,to,adj){
 fit=density(x,from=from,to=to,adjust=adj,n=301)
 data.frame(key=id,x=fit$x,y=fit$y)
}
q=do.call(rbind,lapply(c('age','T','N','sex'),function(id)dens(100*s[[paste0(id,'.shap')]],id,-25,35,1)))
p=do.call(rbind,lapply(c('ML','Cox'),function(id)dens(d$risk[d$model==id],id,0,1,.85)))
write.csv(q,file.path(out,'contributions.csv'),row.names=FALSE)
write.csv(p,file.path(out,'density.csv'),row.names=FALSE)
