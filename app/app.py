from pathlib import Path

import joblib
import pandas as pd
import streamlit as st

ROOT = Path(__file__).parent.parent

st.set_page_config(page_title="RTO Risk Predictor", layout="wide")


@st.cache_resource
def load_model():
    return joblib.load(ROOT / "models" / "rto_model.joblib")


@st.cache_data
def load_data():
    orders = pd.read_csv(ROOT / "data" / "cleaned" / "orders_clean.csv",
                         usecols=["order_id", "order_date", "customer_id",
                                  "order_value", "payment_mode", "order_status"],
                         parse_dates=["order_date"])
    customers = pd.read_csv(ROOT / "data" / "cleaned" / "customers_clean.csv")
    return orders, customers


def rate(part, total):
    return f"{part / total:.1%}" if total else "No data"


saved = load_model()
orders, customers = load_data()

st.title("RTO Risk Predictor")
st.caption("Trained on synthetic data. For learning and demonstration only.")

# Customer details
st.subheader("Customer details")
customer_id = st.selectbox(
    "Customer ID (leave blank for a new customer)",
    options=sorted(customers["customer_id"]),
    index=None,
    placeholder="Type or select a Customer ID",
    filter_mode="contains")
past_rto = 0

if customer_id:
    profile = customers[customers["customer_id"] == customer_id]
    mine = orders[orders["customer_id"] == customer_id]

    if profile.empty:
        st.warning("Customer ID not found. Treated as a new customer.")
    else:
        info = profile.iloc[0]
        age = "Unknown" if pd.isna(info["age"]) else int(info["age"])
        signup = "Unknown" if pd.isna(info["signup_date"]) else info["signup_date"]
        st.write(f"**Gender:** {info['gender']} | **Age:** {age} | "
                 f"**Home city:** {info['home_city']} | **Signup date:** {signup}")

        count = mine["order_status"].value_counts()
        delivered = int(count.get("Delivered", 0))
        returned = int(count.get("Returned", 0))
        rto = int(count.get("RTO", 0))
        shipped = delivered + returned + rto

        a, b, c = st.columns(3)
        a.metric("Total orders", len(mine))
        b.metric("Delivered", delivered)
        c.metric("Returned", returned)
        a.metric("RTO orders", rto)
        b.metric("Cancelled", int(count.get("Cancelled", 0)))
        c.metric("In transit", int(count.get("In Transit", 0)))
        a.metric("RTO rate", rate(rto, shipped))
        b.metric("Return rate", rate(returned, delivered + returned))
        spent = mine.loc[mine["order_status"] == "Delivered", "order_value"].sum()
        c.metric("Delivered value", f"Rs. {spent:,.0f}")

        if 0 < shipped < 5:
            st.info("Fewer than 5 shipped orders, so these rates are not reliable.")

        left, right = st.columns(2)
        with left:
            st.write("**Orders by status**")
            st.bar_chart(count, color="#0F766E", height=300)
        with right:
            st.write("**Orders by payment mode**")
            st.bar_chart(mine["payment_mode"].value_counts(),
                         color="#0F766E", height=300)

        st.write("**Order history**")
        table = mine.sort_values("order_date", ascending=False)[
            ["order_id", "order_date", "payment_mode", "order_value", "order_status"]
        ].copy()
        table["order_date"] = table["order_date"].dt.date
        st.dataframe(table, hide_index=True)

        # Same rule as the model: an RTO is known 15 days after the order date
        known = mine["order_date"] <= pd.Timestamp.today() - pd.Timedelta(days=15)
        past_rto = int(((mine["order_status"] == "RTO") & known).sum())

# Order details
st.subheader("New order details")
left, right = st.columns(2)

with left:
    payment_mode = st.selectbox("Payment mode", ["COD", "UPI", "Card", "Net Banking"])
    ship_city = st.selectbox("City", [
        "Alwar", "Bengaluru", "Chennai", "Delhi", "Gorakhpur", "Hyderabad",
        "Indore", "Jaipur", "Kolkata", "Lucknow", "Mumbai", "Muzaffarpur",
        "Patna", "Pune", "Surat"])
    courier_partner = st.selectbox("Courier", [
        "Delhivery", "Blue Dart", "Ecom Express", "XpressBees", "DTDC"])
    sales_channel = st.selectbox("Sales channel", ["App", "Website", "Marketplace"])
    category = st.selectbox("Category", [
        "Fashion", "Footwear", "Electronics", "Home & Kitchen", "Beauty"])

with right:
    promised_delivery_days = st.slider("Promised delivery days", 2, 10, 4)
    discount_pct = st.selectbox("Discount %", [0, 5, 10, 20, 30, 40, 50, 60])
    quantity = st.slider("Quantity", 1, 5, 1)
    order_value = st.number_input("Order value (Rs.)", 50.0, 40000.0, 1500.0)

order = {
    "payment_mode": payment_mode,
    "ship_city": ship_city,
    "courier_partner": courier_partner,
    "sales_channel": sales_channel,
    "category": category,
    "promised_delivery_days": promised_delivery_days,
    "discount_pct": discount_pct,
    "quantity": quantity,
    "order_value": order_value,
    "past_rto": past_rto,
}

# Assumptions used for the decision
with st.expander("Cost assumptions (change if needed)"):
    success_rate = st.slider("RTOs prevented by a confirmation (%)", 5, 60, 30) / 100
    message_cost = st.number_input("WhatsApp message cost (Rs.)", 0.0, 100.0, 1.0)
    call_cost = st.number_input("Phone call cost (Rs.)", 0.0, 100.0, 15.0)
LOSS_PER_RTO = 144  # average known shipping loss per RTO (Rs.)

# Prediction
if st.button("Predict risk"):
    row = pd.DataFrame([order])[saved["features"]]
    score = saved["model"].predict_proba(row)[0, 1]
    st.metric("RTO risk score", f"{score:.1%}")
    st.progress(float(score))

    if customer_id:
        st.write(f"**Score for customer {customer_id}:** {len(mine)} orders on record, "
                 f"{past_rto} earlier RTOs used in this score.")
    else:
        st.write("**Score for a new customer:** no earlier RTOs used.")

    # Expected shipping loss avoided, minus the cost of each action
    saving = score * success_rate * LOSS_PER_RTO
    net = {"Send a WhatsApp confirmation": saving - message_cost,
           "Call the customer": saving - call_cost}
    action = max(net, key=net.get)

    a, b, c = st.columns(3)
    a.metric("Expected saving", f"Rs. {saving:.2f}")
    b.metric("Net after message", f"Rs. {net['Send a WhatsApp confirmation']:.2f}")
    c.metric("Net after call", f"Rs. {net['Call the customer']:.2f}")

    if net[action] > 0:
        st.warning(f"Suggested action: {action} before shipping.")
    else:
        st.success("Suggested action: process normally.")
    st.caption("Estimate only. It assumes a message and a call prevent the same "
               "share of RTOs, which has not been tested.")

# Model information
st.divider()
st.subheader("Model information")
st.write("Logistic Regression, tested on orders from July 2026 onwards.")

c1, c2, c3 = st.columns(3)
c1.metric("ROC-AUC", "0.774")
c2.metric("Recall", "47.0%")
c3.metric("Precision", "19.1%")

# Business interpretation
st.subheader("How to read the result")
st.write(
    "The suggested action is the one with the highest expected net saving. "
    "A risk score is not proof that an order will be returned, "
    "so it should not be used to reject an order."
)