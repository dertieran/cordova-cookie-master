//
//  CDVCookieMaster.m
//
//
//  Created by Kristian Hristov on 12/16/14.
//
//

#import "CDVCookieMaster.h"
#import <WebKit/WebKit.h>


@implementation CDVCookieMaster

 - (void)getCookieValue:(CDVInvokedUrlCommand*)command
{
    CDVPluginResult* pluginResult = nil;
    NSString* urlString = [command.arguments objectAtIndex:0];
    __block NSString* cookieName = [command.arguments objectAtIndex:1];

    if (urlString != nil) {
        NSArray* cookies = [[NSHTTPCookieStorage sharedHTTPCookieStorage] cookiesForURL:[NSURL URLWithString:urlString]];
        __block NSString *cookieValue;

        [cookies enumerateObjectsUsingBlock:^(id obj, NSUInteger idx, BOOL *stop) {
            NSHTTPCookie *cookie = obj;

            if([cookie.name isEqualToString:cookieName])
            {
                cookieValue = cookie.value;
                *stop = YES;
            }
        }];
        if (cookieValue != nil) {
            pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_OK messageAsDictionary:@{@"cookieValue":cookieValue}];
        } else {
            pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_ERROR messageAsString:@"No cookie found"];
        }

    } else {
        pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_ERROR messageAsString:@"URL was null"];
    }
    [self.commandDelegate sendPluginResult:pluginResult callbackId:command.callbackId];
}

 - (void)setCookieValue:(CDVInvokedUrlCommand*)command
{
    CDVPluginResult* pluginResult = nil;
    NSString* urlString = [command.arguments objectAtIndex:0];
    NSString* cookieName = [command.arguments objectAtIndex:1];
    NSString* cookieValue = [command.arguments objectAtIndex:2];
    NSDictionary* cookieOptions = [command argumentAtIndex:3 withDefault:@{} andClass:[NSDictionary class]];

    NSMutableDictionary *cookieProperties = [NSMutableDictionary dictionary];
    [cookieProperties setObject:cookieName forKey:NSHTTPCookieName];
    [cookieProperties setObject:cookieValue forKey:NSHTTPCookieValue];
    [cookieProperties setObject:urlString forKey:NSHTTPCookieOriginURL];

    id path = [cookieOptions objectForKey:@"path"];
    [cookieProperties setObject:([path isKindOfClass:[NSString class]] ? path : @"/") forKey:NSHTTPCookiePath];

    id maxAge = [cookieOptions objectForKey:@"maxAge"];
    if ([maxAge isKindOfClass:[NSNumber class]]) {
        // NSHTTPCookieMaximumAge is only used for version 1 cookies, so set the equivalent expiry date instead
        [cookieProperties setObject:[NSDate dateWithTimeIntervalSinceNow:[maxAge doubleValue]] forKey:NSHTTPCookieExpires];
    }

    id domain = [cookieOptions objectForKey:@"domain"];
    if ([domain isKindOfClass:[NSString class]]) {
        [cookieProperties setObject:domain forKey:NSHTTPCookieDomain];
    }

    id secure = [cookieOptions objectForKey:@"secure"];
    if ([secure isKindOfClass:[NSNumber class]] && [secure boolValue]) {
        [cookieProperties setObject:@"TRUE" forKey:NSHTTPCookieSecure];
    }

    id httpOnly = [cookieOptions objectForKey:@"httpOnly"];
    if ([httpOnly isKindOfClass:[NSNumber class]] && [httpOnly boolValue]) {
        [cookieProperties setObject:@"TRUE" forKey:@"HttpOnly"];
    }

    if (@available(iOS 13.0, *)) {
        id sameSite = [cookieOptions objectForKey:@"sameSite"];
        if ([sameSite isKindOfClass:[NSString class]]) {
            if ([sameSite caseInsensitiveCompare:@"Lax"] == NSOrderedSame) {
                [cookieProperties setObject:NSHTTPCookieSameSiteLax forKey:NSHTTPCookieSameSitePolicy];
            } else if ([sameSite caseInsensitiveCompare:@"Strict"] == NSOrderedSame) {
                [cookieProperties setObject:NSHTTPCookieSameSiteStrict forKey:NSHTTPCookieSameSitePolicy];
            }
            // There is no NSHTTPCookieSameSitePolicy for "None", WebKit treats a cookie without a policy as SameSite=None
        }
    }

    NSHTTPCookie *cookie = [NSHTTPCookie cookieWithProperties:cookieProperties];
    if (cookie == nil) {
        [self.commandDelegate sendPluginResult:[CDVPluginResult resultWithStatus:CDVCommandStatus_ERROR messageAsString:@"Invalid cookie properties"] callbackId:command.callbackId];
        return;
    }

    if ([self.webView isKindOfClass:[WKWebView class]]) {
        WKWebView* wkWebView = (WKWebView*) self.webView;

        if (@available(iOS 11.0, *)) {
            [wkWebView.configuration.websiteDataStore.httpCookieStore setCookie:cookie completionHandler:^{
                CDVPluginResult* result = [CDVPluginResult resultWithStatus:CDVCommandStatus_OK messageAsString:@"Set cookie executed"];
                [self.commandDelegate sendPluginResult:result callbackId:command.callbackId];
            }];
            return;
        } else {
            pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_ERROR messageAsString:@"WKWebView requires iOS 11+ in order to set the cookie"];
            [self.commandDelegate sendPluginResult:pluginResult callbackId:command.callbackId];

            return;
        }
    } else {
        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookieAcceptPolicy:NSHTTPCookieAcceptPolicyAlways];

        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:cookie];

        NSArray* cookies = [NSArray arrayWithObjects:cookie, nil];

        NSURL *url = [[NSURL alloc] initWithString:urlString];
        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookies:cookies forURL:url mainDocumentURL:nil];
    }

    pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_OK messageAsString:@"Set cookie executed"];
    [self.commandDelegate sendPluginResult:pluginResult callbackId:command.callbackId];
}

- (void)clearCookies:(CDVInvokedUrlCommand*)command
{
    CDVPluginResult* pluginResult = nil;
    
    if ([self.webView isKindOfClass:[WKWebView class]]) {
        if (@available(iOS 11.0, *)) {
            NSSet *websiteDataTypes = [NSSet setWithArray:@[WKWebsiteDataTypeCookies]];
            NSDate *dateFrom = [NSDate dateWithTimeIntervalSince1970:0];
            WKWebView* wkWebView = (WKWebView*) self.webView;
            [wkWebView.configuration.websiteDataStore removeDataOfTypes:websiteDataTypes modifiedSince:dateFrom completionHandler:^{
                [self.commandDelegate sendPluginResult:[CDVPluginResult resultWithStatus:CDVCommandStatus_OK] callbackId:command.callbackId];
            }];
            return;
        } else {
            pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_ERROR messageAsString:@"WKWebView requires iOS 11+ in order to clear cookies"];
            [self.commandDelegate sendPluginResult:pluginResult callbackId:command.callbackId];
            return;
        }
    } else {
        NSHTTPCookie *cookie;
        NSHTTPCookieStorage *storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
        for (cookie in [storage cookies]) {
            [storage deleteCookie:cookie];
        }
        [[NSUserDefaults standardUserDefaults] synchronize];
    }

    pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_OK];
    [self.commandDelegate sendPluginResult:pluginResult callbackId:command.callbackId];
}

- (void)clearCookie:(CDVInvokedUrlCommand*)command
{
    CDVPluginResult* pluginResult = nil;
    NSString* urlString = [command.arguments objectAtIndex:0];
    NSString* cookieName = [command.arguments objectAtIndex:1];

    NSMutableDictionary *cookieProperties = [NSMutableDictionary dictionary];
    [cookieProperties setObject:cookieName forKey:NSHTTPCookieName];
    [cookieProperties setObject:@"InvalidCookie" forKey:NSHTTPCookieValue];
    [cookieProperties setObject:urlString forKey:NSHTTPCookieOriginURL];
    [cookieProperties setObject:@"/" forKey:NSHTTPCookiePath];

    NSHTTPCookie *cookie = [NSHTTPCookie cookieWithProperties:cookieProperties];
    if (cookie == nil) {
        [self.commandDelegate sendPluginResult:[CDVPluginResult resultWithStatus:CDVCommandStatus_ERROR messageAsString:@"Invalid cookie properties"] callbackId:command.callbackId];
        return;
    }

    if ([self.webView isKindOfClass:[WKWebView class]]) {
        WKWebView* wkWebView = (WKWebView*) self.webView;

        if (@available(iOS 11.0, *)) {
            [wkWebView.configuration.websiteDataStore.httpCookieStore setCookie:cookie completionHandler:^{NSLog(@"Cookie cleared in WKWebView");}];
        } else {
            pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_ERROR messageAsString:@"WKWebView requires iOS 11+ in order to clear the cookie"];
            [self.commandDelegate sendPluginResult:pluginResult callbackId:command.callbackId];

            return;
        }
    } else {
        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookieAcceptPolicy:NSHTTPCookieAcceptPolicyAlways];

        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:cookie];

        NSArray* cookies = [NSArray arrayWithObjects:cookie, nil];

        NSURL *url = [[NSURL alloc] initWithString:urlString];
        [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookies:cookies forURL:url mainDocumentURL:nil];
    }

    pluginResult = [CDVPluginResult resultWithStatus:CDVCommandStatus_OK messageAsString:@"Clear cookie executed"];
    [self.commandDelegate sendPluginResult:pluginResult callbackId:command.callbackId];
}

@end
