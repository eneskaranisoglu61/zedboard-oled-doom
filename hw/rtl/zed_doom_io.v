// ZedBoard Doom I/O blok: 320x200x8 cift tampon -> 640x480@60 VGA + HDMI (ADV7511), buton/switch/LED, I2C
//
// AXI-Lite adres haritasi (256 KB):
//   0x00000-0x0F9FF  tampon 0 (320x200, piksel basina 1 bayt)   [yalniz yazma]
//   0x10000-0x1F9FF  tampon 1                                    [yalniz yazma]
//   0x20000-0x207FF  RGB paleti, tampon basina 256 kayit 0x00RRGGBB
//   0x20800-0x20FFF  YCbCr paleti, ayni duzen 0x00YYCbCr
//   0x21000 ID ("ZDOM")       0x21004 FRONT  y:[0] istek  o:[0] istek [1] ekrandaki
//   0x21008 INPUT  [4:0]=C,R,L,D,U  [15:8]=SW7..0
//   0x21014 OLED  y:[7:0] bayt [8] DC  o:[0] mesgul    0x21018 OLED guc [0] VDD [1] VBAT [2] RES#
//   0x2100C LED               0x21010 I2C  y:[0] SCL'yi cek [1] SDA'yi cek  o:[0] SCL [1] SDA
`default_nettype none
module zed_doom_io (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 s_axi_aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axi, ASSOCIATED_RESET s_axi_aresetn" *)
    input  wire        s_axi_aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 s_axi_aresetn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        s_axi_aresetn,
    input  wire [17:0] s_axi_awaddr,
    input  wire [2:0]  s_axi_awprot,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [17:0] s_axi_araddr,
    input  wire [2:0]  s_axi_arprot,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,

    input  wire        pixel_clk,          // 25 MHz

    input  wire [4:0]  btn,                // C R L D U
    input  wire [7:0]  sw,
    output reg  [7:0]  led,

    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b,
    output reg         vga_hs,
    output reg         vga_vs,

    output wire        hd_clk,
    output reg  [15:0] hd_d,
    output reg         hd_de,
    output reg         hd_hsync,
    output reg         hd_vsync,
    inout  wire        hd_scl,
    inout  wire        hd_sda,

    output reg         oled_sclk,          // kart ustundeki 128x32 OLED (SSD1306)
    output reg         oled_sdin,
    output reg         oled_dc,
    output wire        oled_res,
    output wire        oled_vbat,
    output wire        oled_vdd
);
    // ------------------------------------------------------------ AXI-Lite
    wire wr = s_axi_awvalid & s_axi_wvalid & ~s_axi_bvalid;
    assign s_axi_awready = wr;
    assign s_axi_wready  = wr;
    assign s_axi_bresp   = 2'b00;
    assign s_axi_rresp   = 2'b00;
    wire rd = s_axi_arvalid & ~s_axi_rvalid;
    assign s_axi_arready = rd;

    wire wr_fb  = wr & ~s_axi_awaddr[17];
    wire wr_rgb = wr & (s_axi_awaddr[17:11] == 7'b1000000);
    wire wr_ycc = wr & (s_axi_awaddr[17:11] == 7'b1000001);
    wire wr_reg = wr & (s_axi_awaddr[17:12] == 6'b100001);

    reg       front_req, scl_low, sda_low;
    (* ASYNC_REG = "TRUE" *) reg [1:0]  cur_s, scl_s, sda_s;
    (* ASYNC_REG = "TRUE" *) reg [12:0] in_s0, in_s1;
    reg       front_cur;                    // piksel saatinde

    assign hd_scl = scl_low ? 1'b0 : 1'bz;
    assign hd_sda = sda_low ? 1'b0 : 1'bz;

    always @(posedge s_axi_aclk) begin
        cur_s <= {cur_s[0], front_cur};
        scl_s <= {scl_s[0], hd_scl};
        sda_s <= {sda_s[0], hd_sda};
        in_s0 <= {sw, btn};
        in_s1 <= in_s0;
        if (!s_axi_aresetn) begin
            s_axi_bvalid <= 1'b0; s_axi_rvalid <= 1'b0; s_axi_rdata <= 32'd0;
            front_req <= 1'b0; scl_low <= 1'b0; sda_low <= 1'b0; led <= 8'h01;
        end else begin
            if (wr) s_axi_bvalid <= 1'b1;
            else if (s_axi_bready) s_axi_bvalid <= 1'b0;
            if (wr_reg & s_axi_wstrb[0]) case (s_axi_awaddr[4:2])
                3'd1: front_req <= s_axi_wdata[0];
                3'd3: led       <= s_axi_wdata[7:0];
                3'd4: {sda_low, scl_low} <= s_axi_wdata[1:0];
                default: ;
            endcase
            if (rd) begin
                s_axi_rvalid <= 1'b1;
                if (s_axi_araddr[17:12] == 6'b100001) case (s_axi_araddr[4:2])
                    3'd0: s_axi_rdata <= 32'h5A444F4D;
                    3'd1: s_axi_rdata <= {30'd0, cur_s[1], front_req};
                    3'd2: s_axi_rdata <= {16'd0, in_s1[12:5], 3'd0, in_s1[4:0]};
                    3'd3: s_axi_rdata <= {24'd0, led};
                    3'd4: s_axi_rdata <= {30'd0, sda_s[1], scl_s[1]};
                    3'd5: s_axi_rdata <= {31'd0, o_cnt[7]};
                    default: s_axi_rdata <= 32'd0;
                endcase else s_axi_rdata <= 32'd0;
            end else if (s_axi_rready) s_axi_rvalid <= 1'b0;
        end
    end

    // ------------------------------------------------------------ OLED SPI, 6.25 MHz, bosta SCLK=1
    reg [2:0] oled_pw;
    reg [7:0] o_sh;
    reg [7:0] o_cnt;                        // {bit[2:0] kalan, faz[3:0]}, bit7 = mesgul
    assign oled_vdd  = ~oled_pw[0];         // P-MOS anahtarlar: 0 = acik
    assign oled_vbat = ~oled_pw[1];
    assign oled_res  =  oled_pw[2];
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            oled_pw <= 3'b000; o_cnt <= 8'd0; o_sh <= 8'd0;
            oled_sclk <= 1'b1; oled_sdin <= 1'b0; oled_dc <= 1'b0;
        end else if (o_cnt[7]) begin
            oled_sclk <= o_cnt[3];          // ilk 8 vurus dusuk, sonraki 8 yuksek
            oled_sdin <= o_sh[7];
            if (o_cnt[3:0] == 4'd15) o_sh <= {o_sh[6:0], 1'b0};
            o_cnt <= (o_cnt[6:0] == 7'd127) ? 8'd0 : o_cnt + 1'b1;
        end else begin
            oled_sclk <= 1'b1;
            if (wr_reg & s_axi_awaddr[4:2] == 3'd5) begin
                o_sh <= s_axi_wdata[7:0]; oled_dc <= s_axi_wdata[8]; o_cnt <= 8'h80;
            end
            if (wr_reg & s_axi_awaddr[4:2] == 3'd6) oled_pw <= s_axi_wdata[2:0];
        end
    end

    // ------------------------------------------------------------ bellekler
    (* ram_style = "block" *) reg [31:0] fb [0:32767];
    (* ram_style = "block" *) reg [23:0] pal_rgb [0:511];
    (* ram_style = "block" *) reg [23:0] pal_ycc [0:511];

    always @(posedge s_axi_aclk) begin
        if (wr_fb & s_axi_wstrb[0]) fb[s_axi_awaddr[16:2]][7:0]   <= s_axi_wdata[7:0];
        if (wr_fb & s_axi_wstrb[1]) fb[s_axi_awaddr[16:2]][15:8]  <= s_axi_wdata[15:8];
        if (wr_fb & s_axi_wstrb[2]) fb[s_axi_awaddr[16:2]][23:16] <= s_axi_wdata[23:16];
        if (wr_fb & s_axi_wstrb[3]) fb[s_axi_awaddr[16:2]][31:24] <= s_axi_wdata[31:24];
    end
    always @(posedge s_axi_aclk) if (wr_rgb) pal_rgb[s_axi_awaddr[10:2]] <= s_axi_wdata[23:0];
    always @(posedge s_axi_aclk) if (wr_ycc) pal_ycc[s_axi_awaddr[10:2]] <= s_axi_wdata[23:0];

    // ------------------------------------------------------------ 640x480@60 zamanlama
    reg [9:0]  hc = 0, vc = 0;
    reg [15:0] row = 0;                     // kaynak satirin baslangic adresi
    reg [3:0]  acc = 0;                     // 200 -> 480 satir (x2.4), 4:3 gorunum
    (* ASYNC_REG = "TRUE" *) reg [1:0] req_p = 0;
    initial front_cur = 0;

    always @(posedge pixel_clk) begin
        req_p <= {req_p[0], front_req};
        if (hc == 10'd799) begin
            hc <= 0;
            if (vc == 10'd524) begin
                vc <= 0; row <= 0; acc <= 0;
            end else begin
                vc <= vc + 1'b1;
                if (acc >= 4'd7) begin acc <= acc - 4'd7; row <= row + 16'd320; end
                else acc <= acc + 4'd5;
            end
            if (vc == 10'd489) front_cur <= req_p[1];   // dikey boslukta degistir: yirtilma yok
        end else hc <= hc + 1'b1;
    end

    // boru hatti: s1 fb okuma, s2 fb cikis yazmaci, s3 palet, s4 cikis
    wire [15:0] src = row + {7'd0, hc[9:1]};
    reg [31:0] fb_q, fb_q2;
    reg [23:0] rgb_q, ycc_q;
    reg [1:0]  bs1, bs2;
    reg [2:0]  de, hs, vs, odd;
    wire [7:0] idx = fb_q2[{bs2, 3'b000} +: 8];
    always @(posedge pixel_clk) begin
        fb_q  <= fb[{front_cur, src[15:2]}];
        fb_q2 <= fb_q;
        bs1   <= src[1:0];
        bs2   <= bs1;
        rgb_q <= pal_rgb[{front_cur, idx}];
        ycc_q <= pal_ycc[{front_cur, idx}];
        de  <= {de[1:0],  (hc < 10'd640) && (vc < 10'd480)};
        hs  <= {hs[1:0], ~((hc >= 10'd656) && (hc < 10'd752))};
        vs  <= {vs[1:0], ~((vc >= 10'd490) && (vc < 10'd492))};
        odd <= {odd[1:0], hc[0]};

        vga_r  <= de[2] ? rgb_q[23:20] : 4'd0;
        vga_g  <= de[2] ? rgb_q[15:12] : 4'd0;
        vga_b  <= de[2] ? rgb_q[7:4]   : 4'd0;
        vga_hs <= hs[2];
        vga_vs <= vs[2];
        // 16 bit YCbCr 4:2:2: [7:0]=Y, [15:8]=Cb (cift) / Cr (tek)
        // Yatay x2 oldugu icin her cift ayni renk: renk kaybi olmaz.
        hd_d     <= de[2] ? {odd[2] ? ycc_q[7:0] : ycc_q[15:8], ycc_q[23:16]} : 16'h8010;
        hd_de    <= de[2];
        hd_hsync <= hs[2];
        hd_vsync <= vs[2];
    end

    // Ters saat: ADV7511 veriyi goz ortasinda ornekler
    ODDR #(.DDR_CLK_EDGE("SAME_EDGE")) u_clk (
        .Q(hd_clk), .C(pixel_clk), .CE(1'b1), .D1(1'b0), .D2(1'b1), .R(1'b0), .S(1'b0));
endmodule
`default_nettype wire
