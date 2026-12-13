# Load libraries
library(readxl)
library(ggplot2)
library(GGally)
library(dplyr)
options(scipen = 999)
library(ggResidpanel)

# Load Data
df_shortfalls <- read.csv("Data/synthetic_data_positive.csv") # Positive shortfalls only (> 0)
df_full <- read.csv("Data/synthetic_data_full.csv")       # All matters (including <= 0 surpluses)

# Exploratory model - Brief exploration why MLR is not the correct model to use:
mod1 <- lm(Shortfall_Amount ~ Matter_Type + Duration + number_of_timekeepers, data = df_shortfalls)
resid<- resid_panel(mod1, plots = c("resid", "qq"))
ggsave("outputs/residual_panel.png", resid, width = 9, height = 7)

# Boxplot: Shortfalls by Matter_Type
p2 <- ggplot(data = df_shortfalls, aes(x = Matter_Type, y = Shortfall_Amount)) +
  geom_boxplot() +
  scale_y_log10() +
  labs(
    title = "Shortfall Amount by Practice Area (Log Scale)",
    x = "Matter Type",
    y = "Shortfall Amount (Log10)"
  )
ggsave("outputs/shortfall_boxplot.png", p2, width = 8, height = 5)

# Stage 1: Logistic Regression (Probability of a Shortfall)
# 1 = shortfall (> 0), 0 = no shortfall or surplus (<= 0)
stage_1_logistic <- glm(
  Shortfall ~ Duration+Matter_Type+number_of_timekeepers, 
  family = binomial(link = "logit"), 
  data = df_full
)

anova(stage_1_logistic, test = "Chisq")
drop1(stage_1_logistic, test = "Chisq")
summary(stage_1_logistic)

(1 - (3139.6 / 3422.5) = 0.0827

# 4. Stage 2: Gamma GLM (Predicted Shortfall Size when Shortfall > 0)
stage_2_gamma <- glm(
  Shortfall_Amount ~ Duration+Matter_Type+number_of_timekeepers, 
  family = Gamma(link = "log"), 
  data = df_shortfalls
)
anova(stage_2_gamma, test = "F")
summary(stage_2_gamma)
drop1(stage_2_gamma, test = "F")
