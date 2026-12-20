# Rscript FigS2.R result_folder
o=commandArgs(TRUE)[1]
q=read.csv(file.path(o,'quantiles.csv'));g=read.csv(file.path(o,'staging.csv'))
pdf(file.path(o,'FigS2.pdf'),width=8.5,height=4.1,useDingbats=FALSE,pointsize=11)
par(mfrow=c(1,2),mar=c(3.8,4.3,2.8,.8),mgp=c(2.3,.65,0),las=1,tcl=-.25,fg='#23364A',col.axis='#23364A',col.lab='#23364A',family='Helvetica')
plot(0,type='n',xlim=c(0,100),ylim=c(0,40),xlab='Percentile among 942 patients',ylab='',bty='l',xaxs='i',yaxs='i')
abline(h=seq(10,40,10),col='#DFE6E9')
mtext('Absolute risk gap (percentage points)',2,2.6,las=0,cex=.9)
lines(q$percentile,q$GBM_Cox,lwd=2.6,col='#146879')
lines(q$percentile,q$Cox_TN,lwd=2.6,col='#AE4C25',lty=2)
legend('topleft',c('Boosting vs four-variable Cox','Four-variable vs T/N Cox'),col=c('#146879','#AE4C25'),lty=1:2,lwd=2.6,cex=.84,bty='n')
title('a   Prediction gaps in SEER',adj=0,line=1.2,cex.main=1.06)
par(mar=c(3.8,3.4,2.8,1))
plot(0,type='n',xlim=c(.5,4.5),ylim=c(.5,12.5),xaxt='n',yaxt='n',xlab='Molecular subtype',ylab='',bty='n',xaxs='i',yaxs='i')
axis(1,1:4,names(g)[2:5],tick=FALSE);axis(2,12:1,g$staging,tick=FALSE,cex.axis=.82)
cols=colorRampPalette(c('#F3F6F8','#92C9CE','#115666'))(10)
for (i in 1:12) for(j in 1:4){
 v=g[i,j+1];y=13-i
 rect(j-.49,y-.48,j+.49,y+.48,col=cols[v+1],border='white')
 text(j,y,v,col=if(v>=6)'white' else if(v==0)'#788690' else '#123649',cex=.84)
}
title('b   TCGA tumours by T/N category',adj=0,line=1.2,cex.main=1.04)
dev.off()
