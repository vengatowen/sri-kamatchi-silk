-- Add permanent sequential SKUs to existing and future products.
CREATE TABLE "ProductSkuSequence" (
    "id" TEXT NOT NULL,
    "nextValue" INTEGER NOT NULL,
    CONSTRAINT "ProductSkuSequence_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "Product" ADD COLUMN "sku" TEXT;

WITH numbered_products AS (
    SELECT "id",
           ROW_NUMBER() OVER (ORDER BY "createdAt" ASC, "id" ASC) AS sequence_number
    FROM "Product"
)
UPDATE "Product" AS product
SET "sku" = 'SKU-SKS-' || LPAD(numbered_products.sequence_number::TEXT, 3, '0')
FROM numbered_products
WHERE product."id" = numbered_products."id";

CREATE UNIQUE INDEX "Product_sku_key" ON "Product"("sku");

ALTER TABLE "Product" ALTER COLUMN "sku" SET NOT NULL;

INSERT INTO "ProductSkuSequence" ("id", "nextValue")
SELECT 'product', COUNT(*)::INTEGER + 1
FROM "Product";
