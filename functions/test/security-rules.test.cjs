const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { initializeTestEnvironment, assertSucceeds, assertFails } = require("@firebase/rules-unit-testing");
const { doc, getDoc, setDoc } = require("firebase/firestore");
const { ref, uploadBytes, getBytes } = require("firebase/storage");

const projectId = "demo-wisesell-rules";
let testEnv;
const activeProduct = {
  sellerId: "seller-1", name: "Coffee", description: "Fresh coffee",
  price: 120, currency: "ETB", imageUrls: [], status: "active",
  trackInventory: true, stockQuantity: 5, createdAt: new Date(), updatedAt: new Date(),
};

async function seedSeller(uid = "seller-1") {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "sellerProfiles", uid), { status: "approved" });
    await setDoc(doc(context.firestore(), "products", "product-1"), { ...activeProduct, sellerId: uid });
  });
}

test.before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules: fs.readFileSync(path.join(__dirname, "../../firestore.rules"), "utf8"),
    },
    storage: {
      host: "127.0.0.1",
      port: 9199,
      rules: fs.readFileSync(path.join(__dirname, "../../storage.rules"), "utf8"),
    },
  });
});
test.after(async () => { if (testEnv) await testEnv.cleanup(); });
test.beforeEach(async () => { await testEnv.clearFirestore(); await testEnv.clearStorage(); });

test("active products are public but drafts are private", async () => {
  await seedSeller();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "products", "draft-1"), { ...activeProduct, status: "draft" });
  });
  const buyer = testEnv.authenticatedContext("buyer-1").firestore();
  const anonymous = testEnv.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(buyer, "products", "product-1")));
  await assertSucceeds(getDoc(doc(anonymous, "products", "product-1")));
  await assertFails(getDoc(doc(buyer, "products", "draft-1")));
  await assertFails(getDoc(doc(anonymous, "products", "draft-1")));
});

test("only approved sellers can create products as themselves", async () => {
  await seedSeller();
  const seller = testEnv.authenticatedContext("seller-1").firestore();
  const other = testEnv.authenticatedContext("seller-2").firestore();
  await assertSucceeds(setDoc(doc(seller, "products", "new-product"), { ...activeProduct, status: "draft" }));
  await assertFails(setDoc(doc(other, "products", "forged-product"), { ...activeProduct, sellerId: "seller-1" }));
});

test("cart ownership and quantity limits are enforced; client order writes are denied", async () => {
  await seedSeller();
  const buyer = testEnv.authenticatedContext("buyer-1").firestore();
  const other = testEnv.authenticatedContext("buyer-2").firestore();
  const cartPath = ["carts", "buyer-1", "items", "product-1"];
  const validItem = { productId: "product-1", quantity: 2, updatedAt: new Date() };
  await assertSucceeds(setDoc(doc(buyer, ...cartPath), validItem));
  await assertFails(setDoc(doc(other, ...cartPath), validItem));
  await assertFails(setDoc(doc(buyer, ...cartPath), { ...validItem, quantity: 100 }));
  await assertFails(setDoc(doc(buyer, "orders", "forged-order"), { buyerId: "buyer-1", total: 1 }));
});

test("seller applications are owner-created and immutable to clients", async () => {
  const applicant = testEnv.authenticatedContext("applicant-1").firestore();
  const application = {
    userId: "applicant-1", businessName: "Example Store", contactName: "Store Owner",
    phone: "+251900000000", country: "Ethiopia", description: "A small local shop",
    status: "pending", createdAt: new Date(),
  };
  await assertSucceeds(setDoc(doc(applicant, "sellerApplications", "applicant-1"), application));
  await assertFails(setDoc(doc(applicant, "sellerApplications", "applicant-1"), application));
});

test("only an approved seller can upload product images for their own product", async () => {
  await seedSeller();
  const seller = testEnv.authenticatedContext("seller-1").storage();
  const buyer = testEnv.authenticatedContext("buyer-1").storage();
  const bytes = new Uint8Array([0xff, 0xd8, 0xff, 0xd9]);
  await assertSucceeds(uploadBytes(ref(seller, "product-images/seller-1/product-1/photo.jpg"), bytes, { contentType: "image/jpeg" }));
  await assertFails(uploadBytes(ref(buyer, "product-images/seller-1/product-1/forged.jpg"), bytes, { contentType: "image/jpeg" }));
  await assertFails(uploadBytes(ref(seller, "product-images/seller-2/product-1/other.jpg"), bytes, { contentType: "image/jpeg" }));
});

test("buyers can read images belonging to active products", async () => {
  await seedSeller();
  const seller = testEnv.authenticatedContext("seller-1").storage();
  const buyer = testEnv.authenticatedContext("buyer-1").storage();
  const bytes = new Uint8Array([0xff, 0xd8, 0xff, 0xd9]);
  await assertSucceeds(uploadBytes(ref(seller, "product-images/seller-1/product-1/public.jpg"), bytes, { contentType: "image/jpeg" }));
  const downloaded = await assertSucceeds(getBytes(ref(buyer, "product-images/seller-1/product-1/public.jpg"), 32));
  assert.equal(downloaded.byteLength, bytes.byteLength);
});

test("user profiles are private and protected account fields cannot be changed", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "users", "user-1"), {
      email: "owner@example.com", displayName: "Owner", accountType: "buyer",
      createdAt: new Date(), updatedAt: new Date(),
    });
  });
  const owner = testEnv.authenticatedContext("user-1").firestore();
  const other = testEnv.authenticatedContext("user-2").firestore();
  const profile = doc(owner, "users", "user-1");
  await assertSucceeds(getDoc(profile));
  await assertFails(getDoc(doc(other, "users", "user-1")));
  await assertSucceeds(setDoc(profile, { displayName: "Updated", updatedAt: new Date() }, { merge: true }));
  await assertFails(setDoc(profile, { accountType: "seller", updatedAt: new Date() }, { merge: true }));
  await assertFails(setDoc(profile, { email: "changed@example.com", updatedAt: new Date() }, { merge: true }));
});

test("clients cannot create or modify order issues and payment records", async () => {
  const buyer = testEnv.authenticatedContext("buyer-1").firestore();
  await assertFails(setDoc(doc(buyer, "orderIssues", "forged-issue"), {
    orderId: "order-1", reporterId: "buyer-1", message: "Please refund me",
  }));
  await assertFails(setDoc(doc(buyer, "paymentRequests", "forged-payment"), {
    orderId: "order-1", status: "paid",
  }));
  await assertFails(setDoc(doc(buyer, "paymentAttempts", "forged-attempt"), {
    orderId: "order-1", status: "verified",
  }));
  await assertFails(setDoc(doc(buyer, "chapaWebhookEvents", "forged-event"), {
    merchantReference: "WS123", status: "paid",
  }));
});
