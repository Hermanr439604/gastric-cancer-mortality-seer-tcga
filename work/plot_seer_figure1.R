library(ggplot2)
library(patchwork)
library(jsonlite)

audit <- fromJSON("work/expanded_year_audit.json")[["2010_2022_noncardia"]]
annual <- do.call(rbind, lapply(names(audit), function(year) {
  row <- audit[[year]]
  data.frame(year = as.integer(year), n = row$n, dead = row$death,
             alive = row$survived, censored = row$censored,
             missing_T = row$T_unknown, missing_N = row$N_unknown)
}))
cohorts <- c("2010–2019  Development", "2020  Temporal validation", "2021–2022  Follow-up audit")
annual$cohort <- factor(cohorts[ifelse(annual$year <= 2019, 1, ifelse(annual$year == 2020, 2, 3))],
                        levels = cohorts)
groups <- aggregate(cbind(n,dead,alive,censored) ~ cohort, annual, sum)
stopifnot(identical(as.integer(groups$n), c(12209L, 971L, 1979L)))
stopifnot(all(groups$n == groups$dead + groups$alive + groups$censored))
annual$epoch <- ifelse(annual$year <= 2015, "2010–2015",
                     ifelse(annual$year <= 2017, "2016–2017", "2018–2020"))
stages <- aggregate(cbind(n,missing_T,missing_N) ~ epoch, annual[annual$year <= 2020, ], sum)
nn <- format(stages$n, big.mark = ",")
stage_labels <- paste0(stages$epoch, "  (n = ",nn,")")
stage_long <- rbind(
  data.frame(era = stage_labels, feature = "T category", rate = stages$missing_T / stages$n),
  data.frame(era = stage_labels, feature = "N category", rate = stages$missing_N / stages$n)
)
stage_long$era <- factor(stage_long$era, rev(stage_labels))
stage_long$feature <- factor(stage_long$feature, levels = c("T category", "N category"))

ink <- "#152C39"
secondary <- "#4C6069"
grid <- "#E4EAED"
teal <- "#136B74"
blue <- "#325A99"
light <- "#C5CED4"
rust <- "#A4492B"
palette <- setNames(c(teal, blue, light), cohorts)
theme_set(theme_minimal(base_size = 8.6, base_family = "Arial") +
  theme(
    text = element_text(colour = ink),
    axis.text = element_text(colour = secondary, size = 7.5),
    axis.title = element_text(size = 8, colour = ink),
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold", colour = ink, size = 10, margin = margin(b = 7)),
    plot.subtitle = element_text(colour = secondary, size = 7.4, margin = margin(b = 6)),
    plot.title.position = "plot",
    plot.margin = margin(6, 10, 5, 7)
  ))

a <- ggplot(annual, aes(year, n)) +
  geom_hline(yintercept = c(0,500,1000,1500), colour = grid, linewidth = .35) +
  geom_col(aes(fill = cohort), width = .67) +
  geom_vline(xintercept = c(2015.5, 2017.5), linetype = "dashed", linewidth = .38, colour = "#83949C") +
  annotate("text", x = c(2012.5,2016.5,2020),
           y = 1595, label = c("AJCC 7 derived", "SEER Combined", "EOD 2018 derived"),
           colour = secondary, family = "Arial", size = 2.6) +
  scale_fill_manual(values = palette, guide = "none") +
  scale_x_continuous(breaks = 2010:2022, expand = expansion(add = .51)) +
  scale_y_continuous(limits = c(0,1690), breaks = c(0,500,1000,1500),
                     labels = scales::label_comma(), expand = expansion(mult = c(.01,0))) +
  labs(title = "a   Candidate patients by diagnosis year",
       subtitle = "Development 2010–2019  |  Temporal validation 2020  |  Follow-up audit 2021–2022",
       x = "Diagnosis year", y = "Patients") +
  theme(axis.title.x = element_text(margin = margin(t = 5)))

outcomes <- c("Death by day 1,095","Known alive at day 1,095","Censored before day 1,095")
group_labels <- paste0(substr(groups$cohort, 1, 9), "  (n = ", format(groups$n, big.mark = ",", trim = TRUE), ")")
group_labels[2] <- "2020  (n = 971)"
make_outcome <- function(values, type) data.frame(
  cohort = group_labels, outcome = type, percent = values / groups$n
)
bdata <- rbind(make_outcome(groups$dead,outcomes[1]), make_outcome(groups$alive,outcomes[2]),
               make_outcome(groups$censored,outcomes[3]))
bdata$cohort <- factor(bdata$cohort, rev(group_labels))
bdata$outcome <- factor(bdata$outcome, levels = outcomes)
b <- ggplot(bdata, aes(percent, cohort, fill = outcome)) +
  geom_col(position = position_stack(reverse = TRUE), width = .55) +
  geom_text(aes(label = ifelse(percent >= .12, scales::percent(percent, accuracy = 1), ""),
                colour = outcome), position = position_stack(vjust = .5, reverse = TRUE),
            fontface = "bold", size = 2.8, family = "Arial") +
  scale_colour_manual(values = setNames(c("white","white",ink),outcomes), guide = "none") +
  scale_fill_manual(values = setNames(c(rust,teal,light),outcomes)) +
  scale_x_continuous(limits = c(0,1.00001), breaks = c(0,.25,.5,.75,1),
                     labels = scales::label_percent(), expand = expansion(mult = c(0,0))) +
  labs(title = "b   Three-year outcome ascertainment", x = "Percent of candidates", y = NULL, fill = NULL) +
  guides(fill = guide_legend(ncol = 1)) +
  theme(legend.position = "bottom", legend.justification = "left",
        legend.key.size = unit(8,"pt"), legend.text = element_text(size = 7),
        legend.box.margin = margin(0,0,0,-3), plot.margin = margin(6,6,3,7),
        axis.text.y = element_text(size = 7.2))

c <- ggplot(stage_long, aes(rate, era, colour = feature, shape = feature)) +
  geom_vline(xintercept = seq(0,.08,.02), colour = grid, linewidth = .35) +
  geom_point(size = 2.5, position = position_dodge(width = .36)) +
  scale_colour_manual(values = c(teal, rust)) +
  scale_shape_manual(values = c(16,17)) +
  scale_x_continuous(limits = c(0,.081), breaks = seq(0,.08,.02), labels = scales::label_percent(),
                     expand = expansion(mult = c(0,.015))) +
  labs(title = "c   Unresolved staging categories",
       x = "Percent of candidates", y = NULL, colour = NULL, shape = NULL) +
  theme(legend.position = "bottom", legend.justification = "left",
        legend.key.size = unit(8,"pt"), legend.text = element_text(size = 7),
        legend.box.margin = margin(0,0,0,-3), plot.margin = margin(6,8,3,8),
        axis.text.y = element_text(size = 7.2))

figure <- (wrap_elements(full = a) / (b | c)) +
  plot_layout(heights = c(1.06,1)) +
  plot_annotation(
    theme = theme(
      plot.title = element_text(family = "Arial", size = 14, face = "bold", colour = ink),
      plot.subtitle = element_text(family = "Arial", size = 8.5, colour = secondary, margin = margin(t=3,b=5)),
      plot.caption = element_text(family = "Arial", size = 7, colour = secondary, hjust = 0,
                                  margin = margin(t = 1)),
      plot.margin = margin(8, 10, 6, 10),
      plot.background = element_rect(fill = "white", colour = NA)
    )
  )
size <- c(183, 143) / 25.4
outputs <- "outputs/Figure_1_SEER_cohort"
ggsave(paste0(outputs, ".pdf"), figure, device = cairo_pdf, width = size[1], height = size[2], bg = "white")
ggsave(paste0(outputs, ".png"), figure, device = ragg::agg_png, width = size[1], height = size[2],
       dpi = 300, bg = "white")
