import test from "node:test";
import assert from "node:assert/strict";
import {centavosItem,centavos,moeda} from "../src/services/valores.js";
test("arredondamento de itens em centavos compatível com SQL",()=>{
 assert.equal(centavosItem("1","10.005"),1001);
 assert.equal(centavosItem("2","5"),1000);
 assert.equal(centavosItem("1","10.005")+centavosItem("2","5"),centavos("20.01"));
});
test("precisão inválida e valores negativos não geram saldo",()=>{
 assert.equal(centavos("10.001"),0);
 assert.equal(centavos("-1"),0);
 assert.equal(centavosItem("1.0001","2"),0);
 assert.equal(moeda(1001),"10.01");
});
