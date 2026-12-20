library(ggplot2)
library(patchwork)
library(jsonlite)
read_result <- function(name) read.csv(file.path("work/formal",name),check.names=FALSE)
out <- fromJSON("work/formal/summary.json")
rank <- read_result("ranking_development.csv")
metric <- read_result("temporal_performance.csv")
cal <- read_result("temporal_calibration.csv")
risk <- read_result("risk_private.csv")
imp <- read_result("shap_importance.csv")
shap <- read_result("shap_private.csv")
ink <- "#152C39"
slate <- "#4C6069"
grid <- "#E4EAED"
teal <- "#136B74"
rust <- "#A4492B"
blue <- "#325A99"
pal <- c("Cox"=blue,"ML"=teal)
model_lab <- c(Cox="Four-variable Cox",ML="Selected model")
theme_set(theme_minimal(base_size=9,base_family="Arial")+
 theme(text=element_text(colour=ink),axis.text=element_text(colour=slate,size=7.5),
       axis.title=element_text(colour=ink,size=8),plot.title=element_text(colour=ink,face="bold",size=10,margin=margin(b=6)),
       plot.title.position="plot",panel.grid.minor=element_blank(),panel.grid.major=element_line(colour=grid,linewidth=.35),
       plot.margin=margin(7,8,5,8),legend.text=element_text(size=7.4,colour=ink),
       legend.key.size=unit(11,"pt"),legend.title=element_blank()))
annotation <- function(title,subtitle,caption) {
  plot_annotation(theme=theme(
    plot.title=element_text(family="Arial",size=14,face="bold",colour=ink),
    plot.subtitle=element_text(family="Arial",size=8.5,colour=slate,margin=margin(t=3,b=5)),
    plot.caption=element_text(family="Arial",size=7,colour=slate,hjust=0,margin=margin(t=5)),
    plot.margin=margin(9,9,7,9)))
}
export <- function(plot,stem,height) {
  ggsave(file.path("outputs",paste0(stem,".pdf")),plot,width=183,height=height,units="mm",device=cairo_pdf,bg="white")
  ggsave(file.path("outputs",paste0(stem,".png")),plot,width=183,height=height,units="mm",
         device=ragg::agg_png,dpi=300,bg="white")
}
display_name <- function(x) sub("survival - SVM","Survival SVM",x,fixed=TRUE)

valid <- rank[rank$eligible,]
top <- head(valid[!duplicated(valid$prediction_group),],10)
counts <- table(valid$prediction_group)
top$display <- paste0(display_name(top$configuration),
                      ifelse(counts[as.character(top$prediction_group)]>1,
                             paste0("  ×",counts[as.character(top$prediction_group)]),""))
top$label <- factor(top$display,rev(top$display))
top$selected <- top$configuration==out$winner
reference <- out$selected_oof[[3]]
top$delta <- top$five_fold_brier-reference
a <- ggplot(top,aes(delta,label))+
  geom_vline(xintercept=0,colour=slate,linewidth=.45,linetype=2)+
  geom_segment(aes(x=0,xend=delta,yend=label),colour="#C9D6DA",linewidth=.75)+
  geom_point(aes(shape=selected,colour=selected),size=2.5)+
  scale_colour_manual(values=c(teal,rust),guide="none")+scale_shape_manual(values=c(16,18),guide="none")+
  expand_limits(x=0)+labs(title="a   Development candidate ranking",x="Brier score difference from Cox",y=NULL)+
  theme(panel.grid.major.y=element_blank())

post <- metric[match(c("Brier_ML_minus_Cox","Brier_Cox_minus_TN_Cox"),metric$metric),]
post$contrast <- factor(c("Selected model − Cox","Cox − T/N Cox"),levels=c("Cox − T/N Cox","Selected model − Cox"))
b <- ggplot(post,aes(estimate,contrast))+
  geom_vline(xintercept=0,linetype=2,colour=slate,linewidth=.45)+
  geom_segment(aes(x=lower,xend=upper,yend=contrast),colour=teal,linewidth=.85)+
  geom_point(colour=teal,size=2.6)+
  labs(title="b   Paired error differences",x="Brier score difference (95% CI)",y=NULL)+
  theme(panel.grid.major.y=element_blank(),axis.text.y=element_text(size=7.2))
lims <- c(0,1)
c <- ggplot(cal,aes(predicted,observed,colour=model,fill=model,linetype=model))+
  geom_ribbon(aes(ymin=lower,ymax=upper),linewidth=0,alpha=.13,show.legend=FALSE)+
  geom_abline(slope=1,intercept=0,linetype=3,colour=slate,linewidth=.45)+
  geom_line(linewidth=.75)+
  coord_equal(xlim=lims,ylim=lims,expand=FALSE)+
  scale_colour_manual(values=pal,labels=model_lab)+scale_fill_manual(values=pal)+
  scale_linetype_manual(values=c(Cox=2,ML=1),labels=model_lab)+
  scale_x_continuous(labels=scales::label_percent())+scale_y_continuous(labels=scales::label_percent())+
  labs(title="c   Three-year calibration",x="Predicted mortality",y="Observed mortality")+
  theme(legend.position="bottom")
e <- ggplot(risk,aes(risk,colour=model,linetype=model))+
  geom_density(aes(y=after_stat(density)),linewidth=.75,adjust=.85)+
  scale_colour_manual(values=pal,labels=model_lab)+
  scale_linetype_manual(values=c(Cox=2,ML=1),labels=model_lab)+
  scale_x_continuous(limits=lims,labels=scales::label_percent())+
  labs(title="d   Predicted risk distribution",x="Predicted mortality",y="Density")+
  theme(legend.position="none")
figure2 <- ((a|b)/(c|e))+plot_layout(heights=c(1,1.25))+
 annotation("Model selection and temporal validation",
   paste0("Selected configuration: ",display_name(out$winner),"  |  SEER 2020 (n = ",out$n_validation,")"),
   "Lower Brier indicates smaller error. × indicates equivalent candidates in a. Bands are pointwise 95% intervals.")
export(figure2,"Figure_2_SEER_model_validation",156)

pretty <- c(age="Age",sex="Sex",T="T category",N="N category")
importance_order <- imp$variable[order(imp$mean_abs)]
imp$variable <- factor(imp$variable,levels=importance_order,labels=pretty[importance_order])
a3 <- ggplot(imp,aes(100*mean_abs,variable))+
  geom_col(fill=teal,width=.58)+
  geom_text(aes(label=sprintf("%.1f",100*mean_abs)),hjust=-.18,size=2.8,colour=ink,family="Arial")+
  scale_x_continuous(expand=expansion(mult=c(0,.2)))+
  labs(title="a   Global contribution",x="Mean absolute SHAP (percentage points)",y=NULL)+
  theme(panel.grid.major.y=element_blank())
qplot <- do.call(rbind,lapply(importance_order,function(key) {
  value <- shap[[paste0(key,".shap")]]*100
  x <- quantile(value,c(.05,.25,.5,.75,.95),names=FALSE)
  data.frame(variable=pretty[key],p05=x[1],p25=x[2],p50=x[3],p75=x[4],p95=x[5])
}))
qplot$variable <- factor(qplot$variable,levels=pretty[importance_order])
b3 <- ggplot(qplot,aes(p50,variable))+
  geom_vline(xintercept=0,linetype=2,colour=slate,linewidth=.45)+
  geom_segment(aes(x=p05,xend=p95,yend=variable),linewidth=.55,colour=blue)+
  geom_segment(aes(x=p25,xend=p75,yend=variable),linewidth=2.8,colour=blue,lineend="round")+
  geom_point(shape=21,fill="white",colour=blue,size=2.2,stroke=.65)+
  labs(title="b   Signed contribution across patients",x="SHAP (percentage points)",y=NULL)+
  theme(panel.grid.major.y=element_blank())
figure3 <- (a3 | b3) +
  annotation("Contributions to predicted three-year mortality",
             paste0("Selected ", display_name(out$winner), " model applied to SEER 2020 (n = ", out$n_validation, ")"),
             "Panel b shows the median, interquartile range and 5th–95th percentile range.")
export(figure3, "Figure_3_SEER_SHAP", 79)
write.csv(qplot, "work/formal/shap_summary_quantiles.csv", row.names = FALSE)
