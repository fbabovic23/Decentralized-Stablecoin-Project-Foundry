// SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {Test} from "forge-std/Test.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DeployDSC} from "../../script/DeployDSC.s.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/ERC20Mock.sol";
import "forge-std/console.sol";
import {MockV3Aggregator} from "../mocks/MockV3Aggregator.sol";

contract DSCEngineTest is Test {
    DeployDSC deployer;
    DecentralizedStableCoin public dsc;
    DSCEngine public dsce;
    HelperConfig public config;
    address public wethPriceFeed;
    address public wbtcPriceFeed;
    address public weth;
    address public wbtc;

    address public USER = makeAddr("user");
    address public liquidator = makeAddr("lliquidator");

    uint256 public constant AMOUNT_COLLATERAL = 10 ether;
    uint256 public constant AMOUNT_COLLATERAL_OF_LIQUIDATOR = 20 ether;
    uint256 public constant AMOUNT_TO_MINT = 100 ether;
    uint256 public constant STARTING_ERC20_BALANCE = 50 ether;

    function setUp() public {
        deployer = new DeployDSC();

        (dsc, dsce, config) = deployer.run();

        (wethPriceFeed, wbtcPriceFeed, weth, wbtc,) = config.activeNetworkConfig();

        ERC20Mock(weth).mint(USER, STARTING_ERC20_BALANCE);
    }

    //////////////////////////////////////////////////////////////////////
    ////////////////////////    Constructor  Test     ////////////////////
    //////////////////////////////////////////////////////////////////////

    address[] public tokenAddresses;
    address[] public priceFeedAddresses;

    function testRevertIfTokenLengthDoesntMatchPriceFeeds() public {
        tokenAddresses.push(weth);
        priceFeedAddresses.push(wethPriceFeed);
        priceFeedAddresses.push(wbtcPriceFeed);

        vm.expectRevert(DSCEngine.DSCEngine__TokenAddressAndPriceFeedAddressesMustBeSameLength.selector);
        new DSCEngine(tokenAddresses, priceFeedAddresses, address(dsc));
    }

    function testGetTokenAmountFromUsd() public {
        uint256 usdAmount = 100 ether;
        uint256 expectedWeth = 0.025 ether;
        uint256 actualWeth = dsce.getTokenAmountFromUsd(weth, usdAmount);
        assertEq(expectedWeth, actualWeth);
    }

    //////////////////////////////////////////////////////////////////////
    ////////////////////////    Price Test     //////////////////////////
    //////////////////////////////////////////////////////////////////////

    function testGetUsdValue() public {
        uint256 ethAmount = 15 ether;
        uint256 expectedUsd = 60000e18;

        uint256 actualUsd = dsce.getUsdValue(weth, ethAmount);
        assertEq(expectedUsd, actualUsd);
    }

    //////////////////////////////////////////////////////////////////////
    /////////////////   depostiCollateral Test     ///////////////////////
    //////////////////////////////////////////////////////////////////////

    function testRevertIfCollateralZero() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);

        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThenZero.selector);
        dsce.depositCollateral(weth, 0);
        vm.stopPrank();
    }

    function testRevertsWithUnapprovedCollateral() public {
        ERC20Mock ranToken = new ERC20Mock("RAN", "RAN", USER, AMOUNT_COLLATERAL);
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NotAllowedToken.selector);
        dsce.depositCollateral(address(ranToken), AMOUNT_COLLATERAL);
    }

    modifier depositedCollateral() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);
        dsce.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
        _;
    }

    function testCanDepositCollateralAndGetAccountInfo() public depositedCollateral {
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = dsce.getAccountInformation(USER);

        uint256 expectedTotalDscMinted = 0;
        uint256 expectedDepositAmount = dsce.getTokenAmountFromUsd(weth, collateralValueInUsd);

        assertEq(totalDscMinted, expectedTotalDscMinted);
        assertEq(AMOUNT_COLLATERAL, expectedDepositAmount);
    }

    function testTokenAddressOfCollateralUpdatedAfterTwoDeposits() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);
        console.log();
        dsce.depositCollateral(weth, AMOUNT_COLLATERAL);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);
        console.log(dsce.getCollateralDeposited(USER, weth));
        dsce.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();

        uint256 amountCollateral = dsce.getCollateralDeposited(USER, weth);
        assertEq(2 * AMOUNT_COLLATERAL, amountCollateral);
    }

    function testMappingOfUseresTokenCollateralUpdatedAfterDeposit() public depositedCollateral {
        uint256 amountCollateral = dsce.getCollateralDeposited(USER, weth);
        assertEq(AMOUNT_COLLATERAL, amountCollateral);
    }

    function testUpdateOfContractsBalanceAfterDeposit() public depositedCollateral {
        uint256 contractBalance = ERC20Mock(weth).balanceOf(address(dsce));
        assertEq(contractBalance, AMOUNT_COLLATERAL);
    }

    //////////////////////////////////////////////////////////////////////
    //////////////////////  deposit and mintDsc Test     /////////////////
    //////////////////////////////////////////////////////////////////////

    modifier depositedCollateralAndMintedDsc() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);
        dsce.depositCollateralAndMintDsc(weth, AMOUNT_COLLATERAL, AMOUNT_TO_MINT);
        vm.stopPrank();
        _;
    }

    function testDepositCollateralAndMintDsc() public depositedCollateralAndMintedDsc {
        uint256 userBalance = dsc.balanceOf(USER);
        assertEq(userBalance, AMOUNT_TO_MINT);
    }

    //////////////////////////////////////////////////////////////////////
    //////////////////////  mintDsc Test     /////////////////////////////
    //////////////////////////////////////////////////////////////////////

    function testCanMintDsc() public depositedCollateral {
        vm.prank(USER);
        dsce.mintDsc(AMOUNT_TO_MINT);

        uint256 userBalance = dsc.balanceOf(USER);
        assertEq(userBalance, AMOUNT_TO_MINT);
    }

    function testRevertsMintingZeroDsc() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);
        dsce.depositCollateral(weth, AMOUNT_COLLATERAL);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThenZero.selector);
        dsce.mintDsc(0);
        vm.stopPrank();
    }

    function testHealtFactorIsBrokenWhenMintDsc() public depositedCollateral {
        (, int256 price,,,) = MockV3Aggregator(wethPriceFeed).latestRoundData();
        uint256 amountToMint =
            ((uint256(price) * dsce.getAdditionalFeedPrecision()) * AMOUNT_COLLATERAL) / dsce.getPrecision();

        vm.startPrank(USER);
        uint256 expectedHealthFactor = dsce.calculateHealthFactor(amountToMint, dsce.getAccountCollateralValue(USER));
        vm.expectRevert(abi.encodeWithSelector(DSCEngine.DSCEngine__BreaksHealthFactor.selector, expectedHealthFactor));
        dsce.mintDsc(amountToMint);
        vm.stopPrank();
    }

    //////////////////////////////////////////////////////////////////////
    //////////////////////  redeemCollateral Test     ////////////////////
    //////////////////////////////////////////////////////////////////////

    function testRedeemCollateral() public depositedCollateral {
        uint256 balanceOfUser = ERC20Mock(weth).balanceOf(USER);
        uint256 startingCollateralOfUser = dsce.getCollateralDeposited(USER, weth);

        assertEq(startingCollateralOfUser, AMOUNT_COLLATERAL);
        vm.startPrank(USER);

        dsce.redeemCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
        assertEq(balanceOfUser + AMOUNT_COLLATERAL, STARTING_ERC20_BALANCE);
        uint256 endingCollateralOfUser = dsce.getCollateralDeposited(USER, weth);
        assertEq(endingCollateralOfUser, 0);
    }

    function testRevertsIfZeroRedeem() public depositedCollateral {
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThenZero.selector);
        dsce.redeemCollateral(weth, 0);
        vm.stopPrank();
    }

    /////////////////////////////////////////////////////////////////////
    //////////////////  redeemCollateral for DSC Test    ///////////////
    ////////////////////////////////////////////////////////////////////

    function testRevertWhenZeroRedeemCollateralForDsc() public depositedCollateralAndMintedDsc {
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThenZero.selector);
        dsce.redeemCollateralForDsc(weth, 0, AMOUNT_TO_MINT);
        vm.stopPrank();
    }

    function testRedeemCollateralForDsc() public depositedCollateralAndMintedDsc {
        vm.startPrank(USER);
        uint256 startingDscOfUser = dsc.balanceOf(USER);

        assertEq(startingDscOfUser, AMOUNT_TO_MINT);

        uint256 startingCollateralValue = dsce.getCollateralDeposited(USER, weth);
        assertEq(startingCollateralValue, AMOUNT_COLLATERAL);

        dsc.approve(address(dsce), AMOUNT_TO_MINT);
        dsce.redeemCollateralForDsc(weth, AMOUNT_COLLATERAL, AMOUNT_TO_MINT);
        uint256 endingCollateralDeposited = dsce.getCollateralDeposited(USER, weth);
        uint256 endingDscOfUser = dsc.balanceOf(USER);
        vm.stopPrank();
        assertEq(endingCollateralDeposited, 0);
        assertEq(endingDscOfUser, 0);
    }

    ///////////////////////////////////////////////////////////////////
    ///////////////////////  burnDSC Test   //////////////////////////
    ////////////////////////////////////////////////////////////////////

    function testRevertIfBurnZeroDsc() public depositedCollateralAndMintedDsc {
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThenZero.selector);
        dsce.burnDsc(0);
    }

    function testBurnDsc() public depositedCollateralAndMintedDsc {
        uint256 startingBalanceOfDsc = dsc.balanceOf(USER);
        assertEq(startingBalanceOfDsc, AMOUNT_TO_MINT);

        vm.startPrank(USER);
        dsc.approve(address(dsce), AMOUNT_TO_MINT);
        dsce.burnDsc(AMOUNT_TO_MINT);

        uint256 endingBalanceOfDsc = dsc.balanceOf(USER);
        assertEq(endingBalanceOfDsc, 0);
    }

    ///////////////////////////////////////////////////////////////////
    ///////////////////////  liquidate Test   //////////////////////////
    ////////////////////////////////////////////////////////////////////

    function testCantLiquidateIfHealthFactorIsGood() public depositedCollateralAndMintedDsc {
        ERC20Mock(weth).mint(liquidator, AMOUNT_COLLATERAL_OF_LIQUIDATOR);

        vm.startPrank(liquidator);

        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL_OF_LIQUIDATOR);
        dsce.depositCollateralAndMintDsc(weth, AMOUNT_COLLATERAL_OF_LIQUIDATOR, AMOUNT_TO_MINT);

        dsc.approve(address(dsce), AMOUNT_TO_MINT);

        vm.expectRevert(DSCEngine.DSCEngine__HealthFactorOk.selector);
        dsce.liquidate(weth, USER, AMOUNT_TO_MINT);

        vm.stopPrank();
    }

    modifier liquidated() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL);
        dsce.depositCollateralAndMintDsc(weth, AMOUNT_COLLATERAL, AMOUNT_TO_MINT);
        vm.stopPrank();

        int256 ethUsdUpdatePrice = 18e8;

        MockV3Aggregator(wethPriceFeed).updateAnswer(ethUsdUpdatePrice);
        ERC20Mock(weth).mint(liquidator, AMOUNT_COLLATERAL_OF_LIQUIDATOR);

        vm.startPrank(liquidator);

        ERC20Mock(weth).approve(address(dsce), AMOUNT_COLLATERAL_OF_LIQUIDATOR);
        dsce.depositCollateralAndMintDsc(weth, AMOUNT_COLLATERAL_OF_LIQUIDATOR, AMOUNT_TO_MINT);
        dsc.approve(address(dsce), AMOUNT_TO_MINT);
        dsce.liquidate(weth, USER, AMOUNT_TO_MINT);

        vm.stopPrank();
        _;
    }

    function testLiqudationPayoutIsCorrect() public liquidated {
        uint256 liquidatorWethBalance = ERC20Mock(weth).balanceOf(liquidator);
        uint256 expectedAmount = dsce.getTokenAmountFromUsd(weth, AMOUNT_TO_MINT)
            + (
                dsce.getTokenAmountFromUsd(weth, AMOUNT_TO_MINT) * dsce.getLiquidationBonus()
                    / dsce.getLiquidationPrecision()
            );

        assertEq(liquidatorWethBalance, expectedAmount);
    }

    function testUserStillHasSomeEthAfterLiqudation() public liquidated {
        uint256 userCollateralBalance = dsce.getCollateralDeposited(USER, weth);

        uint256 liquidatedAmount = dsce.getTokenAmountFromUsd(weth, AMOUNT_TO_MINT)
            + (
                (dsce.getTokenAmountFromUsd(weth, AMOUNT_TO_MINT) * dsce.getLiquidationBonus())
                    / dsce.getLiquidationPrecision()
            );

        uint256 expectedBlance = AMOUNT_COLLATERAL - liquidatedAmount;

        assertEq(userCollateralBalance, expectedBlance);
    }

    function testLiquidatorTakesOnUsersDebt() public liquidated {
        (uint256 liquidatorDscMinted,) = dsce.getAccountInformation(liquidator);
        assertEq(liquidatorDscMinted, AMOUNT_TO_MINT);
    }

    function testUserHasNoMoreDebt() public liquidated {
        (uint256 userDscMinted,) = dsce.getAccountInformation(USER);
        assertEq(userDscMinted, 0);
    }
}
