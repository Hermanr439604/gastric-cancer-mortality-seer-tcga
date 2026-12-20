quant <- function(x) {
  q <- quantile(x,c(.25,.5,.75),names=FALSE)
  sprintf("%.0f [%.0f, %.0f]",q[2],q[1],q[3])
}
features <- c("age","sex","T","N","site")
read_input <- function(file) {
  read.csv(file,colClasses=c(os="NULL",event="NULL"))
}
d <- read_input("work/seer_model_data/development.csv")
v <- read_input("work/seer_model_data/temporal_2020.csv")
tab1 <- function(records) {
  n <- nrow(records)
  label <- c("N","Age, median [Q1, Q3]")
  out <- c(as.character(n),quant(records$age))
  append_level <- function(name,column,levels) {
    for (value in levels) {
      k <- sum(column==value)
      label <<- c(label,paste(name,value,sep=": "))
      out <<- c(out,sprintf("%d (%.1f%%)",k,100*k/n))
    }
  }
  append_level("Sex",records$sex,c("Female","Male"))
  append_level("T",records$T,paste0("T",1:4))
  append_level("N",records$N,paste0("N",0:3))
  append_level("Subsite",ifelse(records$site%in%161:166,"Specified non-cardia","Overlapping/unspecified"),
               c("Specified non-cardia","Overlapping/unspecified"))
  append_level("Survival dates",ifelse(startsWith(records$date_flag,"Complete dates"),"Complete","Incomplete"),
               c("Complete","Incomplete"))
  setNames(out,label)
}
summ <- cbind(development=tab1(d),temporal_validation=tab1(v))
tab <- data.frame(characteristic=rownames(summ),summ,row.names=NULL)
write.csv(tab,"work/formal/table1.csv",row.names=FALSE)
print(tab,row.names=FALSE)
