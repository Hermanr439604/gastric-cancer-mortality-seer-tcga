# Rscript FigS3.R expected
out=commandArgs(TRUE)[1];x=read.csv(file.path(out,'age.csv'))
stopifnot(nrow(x)==18,all(table(x$period,x$gr,x$model)==1))
draw=function(){
 par(mfrow=c(1,2),mar=c(3.7,4,2.3,0.9),mgp=c(2,.4,0),las=1,tcl=-.18,fg='#263640',col.axis='#263640',family='sans')
 for(k in 1:2){
  z=x[x$period==c("OOF","Temporal")[k],]
  plot.new();plot.window(xlim=c(-15,20),ylim=c(0,10.7),xaxs="i",yaxs="i")
  rect(-15,3.9,20,6.8,col='#F0F5F7',border=NA);abline(v=seq(-10,15,5),col='#D3DFE4');abline(v=0,col='#465C69',lwd=1.3)
  axis(1,seq(-10,15,5),cex.axis=.86)
  title(main=c("A   Development | held-out folds","B   Temporal evaluation | 2020")[k],adj=0,cex.main=.96,line=.65)
  title(xlab="Predicted minus observed risk (percentage points)",cex.lab=.76,line=1.8)
  for(j in 1:3){
   a=z[z$gr==c("<65","65-74","75+")[j],];a=a[match(c("TN_Cox","Cox","ML"),a$model),]
   y=8.6-3.2*(j-1)+c(.65,0,-.65)
   col=c('#526472','#007975','#BB511F')
   text(-14.6,y[1]+.55,paste0(c("<65","65-74","75+")[j]," years  /  n = ",format(a$N[1],big.mark=",")),cex=.78,font=2,adj=0)
   segments(100*a$low,y,100*a$high,y,col=col,lwd=2);points(100*a$delta,y,col=col,pch=c(15,16,17),cex=.95)
   axis(2,y,c('T/N','Cox','GBM'),tick=F,cex.axis=.78)
  }
 }
}
pdf(file.path(out,'FigS3.pdf'),width=9,height=4.5,pointsize=11,useDingbats=FALSE);draw();dev.off()
