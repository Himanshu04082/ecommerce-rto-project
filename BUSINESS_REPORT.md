# Business Insights and Recommendations

**Data is synthetic.** Several patterns (COD, city tier, delivery days, courier, discount, customer history) were built into the data. This report shows the analysis method, not real market behaviour.

Period: January 2025 to November 2026. RTO rate = RTO / (Delivered + Returned + RTO).

## Measured Insights
1. The overall RTO rate is 7.55% across 100,154 shipped orders.
2. COD RTO rate is 14.62%, against about 1.8% for prepaid modes. COD is about 44% of shipped orders and 86% of RTO orders.
3. Known RTO shipping loss is Rs. 10,73,978; COD accounts for 86.21%. The average is Rs. 143.45 per RTO with known cost (71 orders excluded).
4. COD RTO is highest in Muzaffarpur (22.75%), Gorakhpur (21.97%) and Alwar (20.25%).
5. COD RTO generally rises with promised delivery days, from 10.79% (2 days) to 24.10% (8 days).
6. DTDC has the highest COD RTO rate in all three city tiers (15.65%, 20.86%, 28.36%).
7. Customers with an earlier RTO have a 9.83% RTO rate, against 7.08% for others.
8. Footwear (15.08%) and Fashion (15.00%) return rates are almost double those of other categories.
9. Return rate is 10.43% with no discount and 12.30% with 40-60% discount.
10. Order value, sales channel and age group show little difference in RTO rate.
11. The monthly RTO rate stays between about 6.6% and 8.5% with no clear trend.
12. The top 20% of customers give 42.16% of delivered revenue.
13. Electronics gives the most profit after shipping (about Rs. 3.18 crore) and has the lowest return rate.

## Likely Drivers (associations, not proven causes)
- **RTO:** payment mode is the strongest signal, followed by customer history and promised delivery days.
- **City:** delivery days and city tier are linked, so their effects are hard to separate.
- **Returns:** the cause cannot be identified, because return reasons in this data do not differ by category.

## Recommendations
| Priority | Action | How to judge success |
|---|---|---|
| 1 | A/B test a WhatsApp confirmation on COD orders | RTO rate and cancellation rate against a control group |
| 2 | Pilot another courier for a random share of DTDC COD orders in Tier 3 cities | RTO rate, delivery time and cost per order |
| 3 | Use the model when the action is costly or capacity is limited | RTOs prevented per rupee spent |
| 4 | Collect reliable return reasons for Footwear and Fashion | Main reason identified by category |
| 5 | Test loyalty offers for high-revenue customers | Repeat purchase rate against a control group |

## A/B Test Plan (not yet run)
**Question:** does a WhatsApp confirmation reduce RTO on COD orders?

- **Groups:** split COD customers randomly 50/50. The test group gets a message before shipping; the control group follows the current process. A customer stays in the same group for the whole test.
- **Main metric:** RTO rate among shipped orders.
- **Also track:** cancellation rate, delivered orders per order placed, and message cost.
- **Sample size:** baseline RTO 14.62%, 5% significance (two-sided), 80% power.

| Reduction to detect | Test RTO rate | Shipped orders per group | Total |
|---|---|---|---|
| 30% | 10.23% | 887 | 1,774 |
| 20% | 11.70% | 2,097 | 4,194 |
| 10% | 13.16% | 8,783 | 17,566 |

- **Duration:** this data averages about 1,900 shipped COD orders a month. Plan for a 20% reduction (about 10 weeks of orders), then wait until delivery results are known.
- **Decision:** roll out if RTO falls, delivered orders per order placed do not drop, and the saving is higher than the message cost.
- **Note:** these sizes assume independent orders. Repeat customers may increase the number needed.

## Estimated Impact (not measured)
Assumption: a confirmation message prevents 30% of COD RTOs and costs Rs. 1 per order.

- Shipping loss avoided: about Rs. 2.78 lakh over 23 months (30% of Rs. 9.26 lakh)
- Message cost: about Rs. 0.44 lakh (44,297 COD shipped orders)
- Net saving: about Rs. 2.33 lakh

The result changes directly with the 30% assumption. It excludes packaging, damage and lost sales from cancellations.

## Limitations
- Within COD orders, model ROC-AUC is only 0.59.
- No action has been tested, so no saving is proven.
- Packaging, advertising and damage costs are not in the data.
- November 2026 is incomplete.

## Future Improvements
- Add address quality, delivery attempts and confirmation status.
- Choose the model threshold using cost, on validation data.
- Validate the approach on real order data.