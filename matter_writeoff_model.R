# Load libraries
library(readxl)
library(ggplot2)
library(GGally)
library(dplyr)
options(scipen = 999)
library(ggResidpanel)
# 1. Load Data (update paths locally; keep data/ in .gitignore)
df_shortfalls <- read.csv("Data/synthetic_data_positive.csv") # Positive shortfalls only (> 0)
df_full <- read.csv("Data/synthetic_data_full.csv")       # All matters (including <= 0 surpluses)
df_ordered <- df_shortfalls[order(-table(df_shortfalls$Matter_Type)[as.character(df_shortfalls$Matter_Type)]), ]

mod1 <- lm(Shortfall_Amount ~ Matter_Type + Duration + number_of_timekeepers, data = df_shortfalls)
resid<- resid_panel(mod1, plots = c("resid", "qq"))
ggsave("outputs/residual_panel.png", resid, width = 9, height = 7)
# Mean and median shortfall by practice area
tapply(df_shortfalls$Shortfall_Amount, df_shortfalls$Matter_Type, FUN = mean, na.rm = TRUE)
tapply(df_shortfalls$Shortfall_Amount, df_shortfalls$Matter_Type, FUN = median, na.rm = TRUE)

p1 <- ggpairs(
  df_ordered,
  columns = c("Duration", "number_of_timekeepers", "Shortfall_Amount"),
  mapping = aes(color = Matter_Type),
  lower = list(
    continuous = wrap(
      "points",
      mapping = aes(size = Matter_Type),
      alpha = 0.45,
      position = position_jitter(width = 0.2, height = 0.2)
    )
  ),
  diag = list(
    continuous = wrap("densityDiag", alpha = 0.35, linewidth = 0.5)
  )
) +
  scale_size_manual(
    values = c(
      "MatterType1" = 2.8,
      "MatterType2" = 3.2,
      "MatterType3" = 3.2,
      "MatterType4" = 2.8,
      "MatterType5" = 1.3,
      "MatterType6" = 3.0,
      "MatterType7" = 1.0
    )
  )
ggsave("outputs/pairs_plot1.1.png", p1, width = 9, height = 7)

# 3. Stage 1: Logistic Regression (Probability of a Shortfall)
# 1 = shortfall (> 0), 0 = no shortfall or surplus (<= 0)
stage_1_logistic <- glm(
  Shortfall ~ Duration+Matter_Type+number_of_timekeepers, 
  family = binomial(link = "logit"), 
  data = df_full
)

anova(stage_1_logistic, test = "Chisq")
drop1(stage_1_logistic, test = "Chisq")
summary(stage_1_logistic)

# Goodness of fit for Logistic Regression - Residual deviance is 3139.6 on 3468 df
1-pchisq(3139.6, df=3468)

df_full$prob_shortfall <- predict(stage_1_logistic, type = "response")

# 4. Stage 2: Gamma GLM (Predicted Shortfall Size when Shortfall > 0)
stage_2_gamma <- glm(
  Shortfall_Amount ~ Duration+Matter_Type+number_of_timekeepers, 
  family = Gamma(link = "log"), 
  data = df_shortfalls
)
anova(stage_2_gamma, test = "F")
summary(stage_2_gamma)
drop1(stage_2_gamma, test = "F")

# -----------------> extra

















# 5. Combine Both Stages for Expected Shortfall
known_levels <- stage_2_gamma$xlevels[["Matter_Type"]]
valid_rows   <- df_full$Matter_Type %in% known_levels

df_full$Possible_Shortfall <- 0
df_full$Possible_Shortfall[valid_rows] <- predict(
  stage_2_gamma, 
  newdata = df_full[valid_rows, ], 
  type = "response"
)

df_full$expected_value <- df_full$prob_shortfall * df_full$Possible_Shortfall

# 6. Model Error Metrics (MAE & RMSE)
mae_value  <- mean(abs(df_full$Shortfall_Amount - df_full$expected_value), na.rm = TRUE)
rmse_value <- sqrt(mean((df_full$Shortfall_Amount - df_full$expected_value)^2, na.rm = TRUE))

cat("MAE:", round(mae_value, 2), "\n")
cat("RMSE:", round(rmse_value, 2), "\n")

# 7. Outlier Diagnostics (Cook's Distance)
png("outputs/cooks_distance.png", width = 800, height = 500)
plot(stage_2_gamma, which = 4, main = "Cook's Distance for Gamma GLM")
dev.off()