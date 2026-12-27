`timescale 1ns/1ps
module ODDR #(parameter DDR_CLK_EDGE="") (output Q,input C,CE,D1,D2,R,S); assign Q = C?D1:D2; endmodule
module tb;
 reg clk=0,pclk=0,rstn=0; always #5 clk=~clk; always #20 pclk=~pclk;
 reg [17:0] aw=0,ar=0; reg awv=0,wv=0,arv=0; reg [31:0] wd=0; wire awr,wr_,bv,arr,rv; wire [31:0] rdt;
 wire [3:0] r,g,b; wire hs,vs,hck,de,hhs,hvs; wire [15:0] hd; tri1 scl,sda; wire [7:0] led;
 zed_doom_io d(.s_axi_aclk(clk),.s_axi_aresetn(rstn),.s_axi_awaddr(aw),.s_axi_awprot(3'd0),.s_axi_awvalid(awv),.s_axi_awready(awr),
 .s_axi_wdata(wd),.s_axi_wstrb(4'hf),.s_axi_wvalid(wv),.s_axi_wready(wr_),.s_axi_bvalid(bv),.s_axi_bready(1'b1),.s_axi_bresp(),
 .s_axi_araddr(ar),.s_axi_arprot(3'd0),.s_axi_arvalid(arv),.s_axi_arready(arr),.s_axi_rdata(rdt),.s_axi_rresp(),.s_axi_rvalid(rv),.s_axi_rready(1'b1),
 .pixel_clk(pclk),.btn(5'b10010),.sw(8'hA5),.led(led),.vga_r(r),.vga_g(g),.vga_b(b),.vga_hs(hs),.vga_vs(vs),
 .hd_clk(hck),.hd_d(hd),.hd_de(de),.hd_hsync(hhs),.hd_vsync(hvs),.hd_scl(scl),.hd_sda(sda),.oled_sclk(osc),.oled_sdin(osd),.oled_dc(odc),.oled_res(ores),.oled_vbat(ovb),.oled_vdd(ovd));
 wire osc,osd,odc,ores,ovb,ovd; reg [8:0] got[0:7]; integer gn=0,gb=0; reg [7:0] gs;
 always @(posedge osc) if(rstn) begin gs={gs[6:0],osd}; gb=gb+1; if(gb==8) begin got[gn]={odc,gs}; gn=gn+1; gb=0; end end
 task ob(input [8:0] b); begin v=1; while(v[0]) rdr(18'h21014,v); w(18'h21014,b); end endtask
 task w(input [17:0] a,input [31:0] v); begin @(posedge clk); #1 aw=a;wd=v;awv=1;wv=1; @(posedge clk); while(!awr) @(posedge clk); #1 awv=0;wv=0; @(posedge clk); end endtask
 task rdr(input [17:0] a,output [31:0] v); begin @(posedge clk); #1 ar=a;arv=1; @(posedge clk); #1 arv=0; while(!rv) @(posedge clk); v=rdt; @(posedge clk); end endtask
 function [7:0] pix(input integer x,y,bf); pix=(x*7+y*13+bf*91)&255; endfunction
 integer i,x,y,bf,err=0,n=0,nde,nl; reg [31:0] v; reg [7:0] e; integer t0,t1;
 task check(input integer bfr); begin
  @(negedge vs); nde=0; y=0;
  while(y<480) begin
   @(posedge de); x=0;
   while(de) begin @(posedge hck); #1; if(de) begin
     e=pix(x/2,(y*5)/12,bfr); n=n+1;
     if({r,g,b}!=={e[7:4],~e[7:4],e[3:0]} || hd[7:0]!==e || hd[15:8]!==((x&1)? (e^8'h55):~e)) begin err=err+1; if(err<8) $display("ERR x%0d y%0d e%h rgb%h%h%h hd%h",x,y,e,r,g,b,hd); end
     x=x+1; end end
   if(x!=640) begin err=err+1; $display("line %0d len %0d",y,x); end
   y=y+1; end end endtask
 initial begin #100 rstn=1; #100;
  for(bf=0;bf<2;bf=bf+1) begin
   for(i=0;i<16000;i=i+1) w(bf*65536+i*4,{pix((i%80)*4+3,i/80,bf),pix((i%80)*4+2,i/80,bf),pix((i%80)*4+1,i/80,bf),pix((i%80)*4,i/80,bf)});
   for(i=0;i<256;i=i+1) begin e=i; w(18'h20000+bf*1024+i*4,{8'd0,e,~e,e[3:0],4'd0}); w(18'h20800+bf*1024+i*4,{8'd0,e,~e,e^8'h55}); end
  end
  rdr(18'h21000,v); if(v!==32'h5A444F4D) begin err=err+1; $display("ID %h",v); end
  rdr(18'h21008,v); if(v!==32'h0000A512) begin err=err+1; $display("IN %h",v); end
  w(18'h2100C,32'h3c); #1 if(led!==8'h3c) err=err+1;
  w(18'h21010,2); #100 rdr(18'h21010,v); if(v!==1||sda!==0||scl!==1) begin err=err+1; $display("I2C %h",v); end
  if({ores,ovb,ovd}!==3'b011) err=err+1; w(18'h21018,7); #20 if({ores,ovb,ovd}!==3'b100) err=err+1;
  ob(9'h0AE); ob(9'h1A5); ob(9'h03C); #3000 if(gn!=3||got[0]!==9'h0AE||got[1]!==9'h1A5||got[2]!==9'h03C) begin err=err+1; $display("OLED %0d %h %h %h",gn,got[0],got[1],got[2]); end
  check(0);
  w(18'h21004,1); #200 rdr(18'h21004,v); $display("front hemen: %b",v[1:0]);
  check(1); rdr(18'h21004,v); if(v[1:0]!==3) begin err=err+1; $display("front %b",v[1:0]); end
  @(negedge vs) t0=$time; @(negedge vs) t1=$time; $display("kare suresi %0d ns, %0d piksel, HATA=%0d",t1-t0,n,err); $finish; end
endmodule
